# Hook that loads front-end assets for depending custom fields and exposes the
# dependency mapping via JavaScript. Inserted into the HTML head of every page.
module RedmineDependingCustomFields
  module Hooks
    class ViewLayoutsBaseHtmlHeadHook < Redmine::Hook::ViewListener
      def view_layouts_base_html_head(_context = {})
        mapping = Rails.cache.fetch('depending_custom_fields/mapping') do
          RedmineDependingCustomFields::MappingBuilder.build
        end
        # an entry holds the values of the parent as well as those of the field
        if Setting.login_required? && !User.current.logged?
          shown = own_field_ids
          mapping = mapping.select { |id, info| shown.include?(id) && shown.include?(info[:parent_id]) }
        else
          hidden = hidden_field_ids
          mapping = mapping.reject { |id, info| hidden.include?(id) || hidden.include?(info[:parent_id]) }
        end

        base_path = if ActionController::Base.respond_to?(:relative_url_root)
                      ActionController::Base.relative_url_root.to_s
                    else
                      ''
                    end

        script = <<~JS.html_safe
          window.DependingCustomFieldData = #{mapping.to_json};
          window.ContextMenuWizardConfig = #{
            {
              basePath: base_path,
              saveFailed: ::I18n.t(:error_save_failed)
            }.to_json
          };
        JS

        javascript_include_tag('depending_custom_fields', plugin: 'redmine_depending_custom_fields') +
          javascript_tag(script) +
          javascript_include_tag('context_menu_wizard', plugin: 'redmine_depending_custom_fields') +
          stylesheet_link_tag('depending_custom_fields', plugin: 'redmine_depending_custom_fields')
      end

      private

      # The user fields on a form of the visitor: My account, or the registration.
      def own_field_ids
        fields = UserCustomField.where(editable: true)
        unless User.current.logged?
          return [] unless Setting.self_registration?

          fields = UserCustomField.none unless Setting.show_custom_fields_on_registration?
          fields = fields.or(UserCustomField.where(is_required: true))
        end
        fields.pluck(:id).map(&:to_s)
      end

      # The fields no role of the user shows: they are on none of the user's forms.
      def hidden_field_ids
        CustomField.where(visible: false).where.not(id: CustomField.visible.select(:id))
                   .pluck(:id).map(&:to_s) - own_field_ids
      end
    end
  end
end
