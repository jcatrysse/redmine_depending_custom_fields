# frozen_string_literal: true

require_relative '../rails_helper'

# The issue list reads the users of its extended user columns at once.
RSpec.describe RedmineDependingCustomFields::Patches::IssueQueryPatch do
  fixtures :users

  let(:status) { IssueStatus.create!(name: "New-#{SecureRandom.hex(3)}") }
  let(:tracker) { Tracker.create!(name: 'Inspection', default_status: status) }
  let(:priority) { IssuePriority.create!(name: "Normal-#{SecureRandom.hex(3)}") }
  let(:project) do
    dcf_create_project.tap do |project|
      project.enabled_module_names = %w[issue_tracking]
      project.trackers = [tracker]
    end
  end
  let(:users) { Array.new(4) { |n| dcf_create_user("inspector-#{n}") } }
  let(:field) do
    IssueCustomField.create!(name: 'Inspectors', field_format: 'extended_user', is_for_all: true, multiple: true,
                             trackers: [tracker], show_active: '1', editable: true, visible: true)
  end
  let(:query) { IssueQuery.new(name: '_', project: project) }

  before do
    User.current = dcf_admin
    users.each { |user| value_of(create_issue, user.id) }
  end

  after { User.current = nil }

  def create_issue
    Issue.create!(project: project, tracker: tracker, status: status, priority: priority, author: dcf_admin, subject: 'Visit')
  end

  def value_of(issue, *ids)
    CustomValue.where(customized: issue, custom_field: field).delete_all
    ids.each { |id| CustomValue.create!(customized: issue, custom_field: field, value: id.to_s) }
  end

  def user_queries(&)
    count = 0
    counter = ->(*, payload) { count += 1 if payload[:name] != 'SCHEMA' && payload[:sql].match?(/SELECT .users.\.\* FROM .users. WHERE/) }
    ActiveSupport::Notifications.subscribed(counter, 'sql.active_record', &)
    count
  end

  def cast(issues)
    issues.sort_by(&:id).map { |issue| shown(issue, issue.custom_field_value(field)) }
  end

  def shown(issue, values)
    field.format.cast_value(field, values, issue)
  end

  it 'reads the users of every issue with one query' do
    query.column_names = ['subject', "cf_#{field.id}"]
    issues = query.issues
    expect(user_queries { expect(cast(issues)).to eq(users.zip) }).to eq(0)
  end

  it 'shows nothing for a deleted user, without asking for it again' do
    query.column_names = ['subject', "cf_#{field.id}"]
    first = Issue.where(project_id: project.id).order(:id).first
    missing = User.maximum(:id) + 100
    value_of(first, missing, users.last.id)
    first = query.issues.min_by(&:id)

    expect(user_queries { expect(shown(first, [missing.to_s, users.last.id.to_s])).to eq([users.last]) }).to eq(0)
  end

  it 'finds the user of a value changed after the list was read' do
    query.column_names = ['subject', "cf_#{field.id}"]
    later = dcf_create_user('inspector-later')
    first = query.issues.min_by(&:id)

    expect(user_queries { expect(shown(first, [later.id.to_s])).to eq([later]) }).to eq(1)
  end

  it 'reads no users when the column is not shown' do
    query.column_names = ['subject']
    expect(query.issues.map(&:listed_extended_users)).to all(be_nil)
  end
end
