# frozen_string_literal: true

require_relative '../rails_helper'

# A user that is added must be one the form offers, whichever way it is saved.
RSpec.describe 'Allowed values of an extended user field' do
  include DcfConfigHelpers

  let(:project) { dcf_create_project }
  let(:tracker) do
    status = IssueStatus.create!(name: "New-#{SecureRandom.hex(3)}")
    Tracker.create!(name: "Task-#{SecureRandom.hex(3)}", default_status: status)
  end
  let(:group) { Group.create!(lastname: "Team-#{SecureRandom.hex(3)}") }
  let(:offered) { member_of_group('offered') }
  let(:field) { user_field }
  let(:refused) { ['Expert is not included in the list'] }

  before { I18n.locale = :en }

  def member_of_group(login, attributes = {})
    user = dcf_create_user("#{login}-#{SecureRandom.hex(3)}")
    user.update_columns(attributes) if attributes.any?
    group.users << user
    user
  end

  def user_field(attributes = {})
    IssueCustomField.create!({ name: 'Expert', field_format: 'extended_user', is_for_all: true, trackers: [tracker],
                               group_ids: [group.id.to_s], show_active: true, exclude_admins: true }.merge(attributes))
  end

  def issue_with(value)
    project.trackers = [tracker]
    issue = Issue.new(project: project.reload, tracker: tracker, author: dcf_admin, subject: 'Pump',
                      status: tracker.default_status, priority: IssuePriority.first || IssuePriority.create!(name: 'Low'))
    issue.custom_field_values = { field.id.to_s => value }
    issue
  end

  def errors_for(value)
    issue = issue_with(value)
    issue.valid?
    issue.errors.full_messages
  end

  it 'accepts a user the form offers, and no user' do
    expect(errors_for(offered.id.to_s)).to eq([])
    expect(errors_for(offered.id)).to eq([])
    expect(errors_for('')).to eq([])
  end

  it 'refuses every user the form does not offer' do
    outside = dcf_create_user("outside-#{SecureRandom.hex(3)}")
    locked = member_of_group('locked', status: User::STATUS_LOCKED)
    admin = member_of_group('boss', admin: true)
    [outside.id, locked.id, admin.id, 0, 999_999, '__group_active__', offered.name].each do |value|
      expect(errors_for(value.to_s)).to eq(refused), value.to_s
    end
  end

  it 'keeps a stored user who is locked or deleted since' do
    issue = issue_with(offered.id.to_s)
    issue.save!
    note = IssueCustomField.create!(name: 'Note', field_format: 'string', is_for_all: true, trackers: [tracker])
    [-> { offered.update_columns(status: User::STATUS_LOCKED) }, -> { User.where(id: offered.id).delete_all }].each do |change|
      change.call
      again = Issue.find(issue.id)
      again.custom_field_values = { note.id.to_s => 'x', field.id.to_s => offered.id.to_s }
      again.valid?
      expect(again.errors.full_messages).to eq([])
    end
  end

  it 'checks only the added users of a field with several' do
    several = user_field(name: 'Experts', multiple: true)
    issue = issue_with('')
    issue.custom_field_values = { several.id.to_s => [offered.id.to_s] }
    issue.save!
    second = member_of_group('second')
    offered.update_columns(status: User::STATUS_LOCKED)
    [[second.id, true], [999_999, false]].each do |id, valid|
      again = Issue.find(issue.id)
      again.custom_field_values = { several.id.to_s => [offered.id.to_s, id.to_s] }
      expect(again.valid?).to be(valid)
    end
  end

  describe 'the setting that says when the server checks' do
    let(:text) { IssueCustomField.create!(name: 'Text', field_format: 'string', is_for_all: true, trackers: [tracker]) }
    let(:outside) { dcf_create_user("outside-#{SecureRandom.hex(3)}") }

    # The queries for the users of the group, and the errors, when another field changes too
    def save_with(issue, value)
      queries = 0
      count = ->(*, payload) { queries += 1 if payload[:sql].include?('groups_users') }
      ActiveSupport::Notifications.subscribed(count, 'sql.active_record') do
        issue.custom_field_values = { field.id.to_s => value, text.id.to_s => SecureRandom.hex(3) }
        issue.save
      end
      [queries, issue.errors.full_messages]
    end

    def stored_issue(user)
      text
      issue = issue_with('')
      issue.save!
      CustomValue.where(customized: issue, custom_field: field).delete_all
      CustomValue.create!(customized: issue, custom_field: field, value: user.id.to_s)
      Issue.find(issue.id)
    end

    it 'runs no query for a value that does not change, by default' do
      [nil, 'changed', 'unknown'].each do |mode|
        field.update!(value_check: mode)
        expect(save_with(stored_issue(offered), offered.id.to_s)).to eq([0, []]), mode.inspect
        expect(save_with(stored_issue(outside), outside.id.to_s)).to eq([0, []]), mode.inspect
        expect(save_with(stored_issue(offered), outside.id.to_s).last).to eq(refused), mode.inspect
      end
    end

    it 'checks nothing, never' do
      field.update!(value_check: 'never')
      expect(save_with(stored_issue(offered), outside.id.to_s)).to eq([0, []])
    end
  end

  describe 'an import' do
    def imported(import, object)
      field_id = field.id
      base = Class.new do
        define_method(:build_object) { |_row, _item| object }
        define_method(:row_value) { |row, key| key == "cf_#{field_id}" ? row : nil }
        define_method(:user) { User.find(1) }
      end
      base.prepend(import)
      ->(text) { base.new.build_object(text, nil) }
    end

    it 'refuses an unknown name and a number with text behind it' do
      import = imported(RedmineDependingCustomFields::Patches::IssueImportPatch, issue_with(''))
      ['Nobody Known', "#{offered.id} Main street", '999999'].each do |text|
        issue = import.call(text)
        issue.valid?
        expect(issue.errors.full_messages).to eq(refused), text
      end
      [offered.name, offered.login, offered.id.to_s].each do |text|
        expect(import.call(text).valid?).to be(true), text
      end
    end

    it 'leaves an unknown name empty when the field is never checked' do
      field.update!(value_check: 'never')
      import = imported(RedmineDependingCustomFields::Patches::IssueImportPatch, issue_with(''))
      expect(import.call('Nobody Known').custom_field_value(field)).to be_blank
      expect(import.call(offered.name).custom_field_value(field)).to eq(offered.id.to_s)
    end

    it 'looks the users of time entries up as well' do
      expect(TimeEntryImport.ancestors).to include(RedmineDependingCustomFields::Patches::IssueImportPatch)
    end

    it 'sets the fields of a time entry the importing user may edit' do
      importer = member_of_group('importer')
      role = dcf_create_role(permissions: [:log_time, :import_time_entries])
      dcf_add_member(importer, project, role)
      fields = [{}, { visible: false, role_ids: [dcf_create_role.id] }].map do |attributes|
        TimeEntryCustomField.create!({ name: "Expert-#{SecureRandom.hex(3)}", field_format: 'extended_user',
                                       group_ids: [group.id.to_s], show_active: true }.merge(attributes))
      end
      import = TimeEntryImport.new(user: importer)
      import.settings = { 'mapping' => { 'project_id' => project.id.to_s, 'hours' => '0',
                                         "cf_#{fields[0].id}" => '1', "cf_#{fields[1].id}" => '1' } }
      entry = import.send(:build_object, ['1', offered.login], 1)

      expect(fields.map { |f| entry.custom_field_value(f).to_s }).to eq([offered.id.to_s, ''])
    end
  end
end
