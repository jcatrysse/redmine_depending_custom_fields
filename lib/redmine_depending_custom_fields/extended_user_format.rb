# frozen_string_literal: true

# Field format that builds on Redmine's user custom field but adds
# filtering options. Administrators can restrict the selectable users by
# group membership, status and whether administrators should appear.

module RedmineDependingCustomFields
  class ExtendedUserFormat < Redmine::FieldFormat::UserFormat
    add 'extended_user'
    self.form_partial = 'custom_fields/formats/extended_user'
    field_attributes :group_ids, :exclude_admins, :show_active, :show_registered, :show_locked, :value_check

    # When the server checks a value: when it changes, or never.
    VALUE_CHECKS = %w[changed never].freeze

    # Use User as target class so the field supports sorting and grouping
    def target_class
      User
    end

    def label
      :label_extended_user
    end

    def edit_as
      'user'
    end

    BOOLEAN = ActiveModel::Type::Boolean.new
    private_constant :BOOLEAN

    def boolean(value)
      BOOLEAN.cast(value) ? true : false
    end

    def possible_values_options(custom_field, object = nil)
      users = filtered_users(custom_field)
      show_active     = show_active?(custom_field)
      show_registered = boolean(custom_field.show_registered)
      show_locked     = boolean(custom_field.show_locked)
      statuses = statuses(custom_field)

      visible_users = statuses.any? ? users.where(status: statuses).to_a : []
      users_by_status = visible_users.group_by(&:status)

      options = []
      if show_active && users_by_status[User::STATUS_ACTIVE].present?
        options << [::I18n.t(:status_active), '__group_active__', {disabled: true, class: 'option-group', style: 'font-weight:bold;'}]
        options += users_by_status[User::STATUS_ACTIVE].sort_by(&:name).map { |u| [u.name, u.id.to_s] }
      end
      if show_registered && users_by_status[User::STATUS_REGISTERED].present?
        options << [::I18n.t(:status_registered), '__group_registered__', {disabled: true, class: 'option-group', style: 'font-weight:bold;'}]
        options += users_by_status[User::STATUS_REGISTERED].sort_by(&:name).map { |u| [u.name, u.id.to_s] }
      end
      if show_locked && users_by_status[User::STATUS_LOCKED].present?
        options << [::I18n.t(:status_locked), '__group_locked__', {disabled: true, class: 'option-group', style: 'font-weight:bold;'}]
        options += users_by_status[User::STATUS_LOCKED].sort_by(&:name).map { |u| [u.name, u.id.to_s] }
      end
      options = [["<< #{::I18n.t(:label_me)} >>", User.current.id]] + options if visible_users.include?(User.current)
      options
    end

    def query_filter_values(custom_field, query)
      users = filtered_users(custom_field)
      show_active     = show_active?(custom_field)
      show_registered = boolean(custom_field.show_registered)
      show_locked     = boolean(custom_field.show_locked)
      statuses = statuses(custom_field)

      visible_users = statuses.any? ? users.where(status: statuses).sorted.to_a : []
      users_by_status = visible_users.group_by(&:status)

      options = []
      if show_active && users_by_status[User::STATUS_ACTIVE].present?
        options += users_by_status[User::STATUS_ACTIVE].map { |u| [u.name, u.id.to_s, ::I18n.t('status_active')] }
      end
      if show_registered && users_by_status[User::STATUS_REGISTERED].present?
        options += users_by_status[User::STATUS_REGISTERED].map { |u| [u.name, u.id.to_s, ::I18n.t('status_registered')] }
      end
      if show_locked && users_by_status[User::STATUS_LOCKED].present?
        options += users_by_status[User::STATUS_LOCKED].map { |u| [u.name, u.id.to_s, ::I18n.t('status_locked')] }
      end

      options.reject! { |opt| opt[1].blank? }
      options.unshift ["<< #{::I18n.t(:label_me)} >>", User.current.id.to_s] if visible_users.include?(User.current)
      options
    end

    def value_check(custom_field)
      VALUE_CHECKS.include?(custom_field.value_check) ? custom_field.value_check : 'changed'
    end

    # A user that is added must be one the form offers (statuses, groups,
    # administrators), looked up with one query, whoever saves: an issue that is
    # copied, mailed or saved by a job keeps its users. The stored ones stay
    # valid, also when the user is deleted since: Redmine's own check then refuses
    # every other change to the custom fields. A field can also be never checked.
    def validate_custom_value(custom_value)
      cf = custom_value.custom_field
      added = user_ids(custom_value.value) - user_ids(custom_value.value_was)
      return [] if added.empty? || value_check(cf) == 'never'

      ids = added.grep(/\A\d+\z/).map(&:to_i)
      offered = statuses(cf).any? && ids.any? ? filtered_users(cf, nil).where(status: statuses(cf), id: ids).pluck(:id) : []
      (added - offered.map(&:to_s)).any? ? [::I18n.t('activerecord.errors.messages.inclusion')] : []
    end

    # A missing show_active counts as true, as the admin form shows it (a field
    # created through the API without it listed nobody).
    def before_custom_field_save(custom_field)
      super
      custom_field.group_ids     = Array(custom_field.group_ids).reject(&:blank?).map(&:to_s)
      custom_field.exclude_admins = boolean(custom_field.exclude_admins)
      custom_field.show_active     = show_active?(custom_field)
      custom_field.show_registered = boolean(custom_field.show_registered)
      custom_field.show_locked     = boolean(custom_field.show_locked)
    end

    private

    def user_ids(value)
      Array.wrap(value).map(&:to_s).reject(&:blank?)
    end

    def show_active?(custom_field)
      custom_field.show_active.nil? ? true : boolean(custom_field.show_active)
    end

    def statuses(custom_field)
      statuses = []
      statuses << User::STATUS_ACTIVE if show_active?(custom_field)
      statuses << User::STATUS_REGISTERED if boolean(custom_field.show_registered)
      statuses << User::STATUS_LOCKED if boolean(custom_field.show_locked)
      statuses
    end

    # A viewer who is not an administrator gets only the users core lets that
    # viewer see (role setting 'Users visibility', Principal.visible); its
    # status rule is left to the field, so locked and registered users stay as
    # the field says.
    def filtered_users(custom_field, viewer = User.current)
      users = User.all
      group_ids = Array(custom_field.group_ids).reject(&:blank?).map(&:to_i)
      users = users.joins(:groups).where(groups: { id: group_ids }).distinct if group_ids.any?
      users = users.where(admin: false) if boolean(custom_field.exclude_admins)
      unless viewer.nil? || viewer.admin?
        users = users.where(id: Principal.visible(viewer).unscope(where: :status).select(:id))
      end
      users
    end
  end
end
