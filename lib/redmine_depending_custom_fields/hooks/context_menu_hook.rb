# View hook that injects a mini wizard for depending custom fields into the
# issue context menu. Only shown when the current user is allowed to edit all
# selected issues.

module RedmineDependingCustomFields
  module Hooks
    class ContextMenuHook < Redmine::Hook::ViewListener
      def view_issues_context_menu_end(ctx = {})
        issues  = Array(ctx[:issues])
        user    = ctx[:controller].try(:current_user) || User.current

        return if issues.any? {|issue| !user.allowed_to?(:edit_issues, issue.project)}

        # offer what the save writes: the fields the user may edit on every issue
        editable_ids = (issues.map(&:editable_custom_fields).reduce(:&) || []).map(&:id)
        parents = ParentMenuBuilder.build(issues).select { |parent| editable_ids.include?(parent[:id].to_i) }
        mapping = Rails.cache.fetch('depending_custom_fields/mapping') do
          MappingBuilder.build
        end
        mapping = mapping.select { |child_id, _| editable_ids.include?(child_id.to_i) }
        parent_ids   = parents.map { |p| p[:id].to_i }
        field_ids    = (parent_ids + mapping.keys.map(&:to_i) +
                        mapping.values.map { |v| v[:parent_id].to_i }).uniq
        fields_by_id = CustomField.where(id: field_ids).index_by(&:id)

        view_context = ctx[:controller].view_context
        view_context.extend(CustomFieldsHelper)
        view_context.extend(ContextMenuWizardHelper)

        view_context.render(
          partial: 'depending_custom_fields/context_menu_wizard',
          collection: parents,
          as: :parent,
          locals: { issues: issues, mapping: mapping, fields_by_id: fields_by_id }
        )
      end
    end
  end
end
