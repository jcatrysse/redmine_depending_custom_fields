# frozen_string_literal: true

module RedmineDependingCustomFields
  module Patches
    # Opens Project → Settings for a user who sees the custom field
    # configuration tab there. The permission does not map projects#settings: it
    # is read: true, which would make that page a read action for every role, and
    # whoever may edit a project then got a Settings page without any tab in a
    # closed project.
    module UserPatch
      def allowed_to?(action, context, options = {}, &)
        super || (context.is_a?(Project) && action.is_a?(Hash) &&
                  action[:controller] == 'projects' && action[:action] == 'settings' &&
                  allowed_to?(:manage_project_custom_field_configuration, context, options, &))
      end
    end
  end
end
