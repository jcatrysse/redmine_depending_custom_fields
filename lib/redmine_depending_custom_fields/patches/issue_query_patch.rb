# frozen_string_literal: true

module RedmineDependingCustomFields
  module Patches
    # The users shown in the extended user columns of an issue list are read with
    # one query, not one per cell. ExtendedUserFormat finds them on the issue.
    module IssueQueryPatch
      def issues(options = {})
        issues = super
        field_ids = columns.filter_map do |column|
          column.custom_field.id if column.is_a?(QueryCustomFieldColumn) && column.custom_field.field_format == 'extended_user'
        end
        return issues if field_ids.empty?

        ids = issues.flat_map do |issue|
          issue.custom_values.filter_map { |value| value.value.to_i if field_ids.include?(value.custom_field_id) && value.value.present? }
        end
        users = ids.index_with(nil).merge(User.where(id: ids.uniq).index_by(&:id))
        issues.each { |issue| issue.listed_extended_users = users }
      end
    end
  end
end
