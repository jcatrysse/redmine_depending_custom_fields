# frozen_string_literal: true

module RedmineDependingCustomFields
  module Patches
    # The users of the extended user columns by id, set by IssueQueryPatch.
    module IssuePatch
      attr_accessor :listed_extended_users
    end
  end
end
