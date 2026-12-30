module RedmineDependingCustomFields
  module Patches
    module IssueImportPatch
      def build_object(row, item)
        issue = super
        return issue unless issue.respond_to?(:editable_custom_field_values)

        # the fields core's import writes: those the importing user may edit
        issue.editable_custom_field_values(user).each do |cfv|
          cf = cfv.custom_field
          next unless cf.field_format == RedmineDependingCustomFields::FIELD_FORMAT_EXTENDED_USER

          raw = row_value(row, "cf_#{cf.id}")
          next if raw.blank?

          users = raw.to_s.split(',').map do |token|
            keyword = token.strip
            next if keyword.blank?

            user = Principal.detect_by_keyword(User.all, keyword)
            user ||= User.find_by_id(keyword.to_i) if keyword.match?(/\A\d+\z/)
            next if user.nil? && cf.format.value_check(cf) == 'never'

            # an unknown user is kept as typed, so the validation refuses the row
            user ? user.id.to_s : keyword
          end.compact

          cfv.value = cf.multiple? ? users : users.first
        end

        issue
      end
    end
  end
end
