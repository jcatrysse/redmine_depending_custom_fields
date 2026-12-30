# frozen_string_literal: true

require_relative '../rails_helper'

# The script recognises core's bulk edit forms by their id. On any other form it
# posts an empty value for a multiple field without a selection.
RSpec.describe 'Bulk edit forms and the form script', type: :request do
  fixtures :users

  let(:script) do
    File.read(File.expand_path('../../assets/javascripts/depending_custom_fields.js', __dir__))
  end
  let(:project) do
    project = dcf_create_project
    project.enabled_module_names = %w[issue_tracking time_tracking]
    project
  end
  let(:issue) { dcf_real_issue(project, dcf_list_field => 'A') }

  before { allow(User).to receive(:current).and_return(dcf_admin) }

  # The form ids the script's closest('...') selectors name.
  def script_form_ids
    script.scan(/closest\('([^']*bulk[^']*)'\)/).map { |(selectors)| selectors.scan(/#(bulk[\w-]+)/).flatten }
  end

  def form_id(path)
    get path
    expect(response).to have_http_status(:ok)
    Nokogiri::HTML(response.body).at_css('form[id^=bulk]')['id']
  end

  it 'recognises the bulk edit form of issues in every place' do
    expect(script_form_ids).to eq([[form_id("/issues/bulk_edit?ids[]=#{issue.id}")]] * 3)
  end

  it 'recognises the bulk edit form of time entries in every place' do
    activity = TimeEntryActivity.create!(name: 'Work')
    entry = TimeEntry.new(project: project, issue: issue, user: dcf_admin, author: dcf_admin,
                          hours: 1, spent_on: Date.current, activity: activity)
    entry.save!

    expect(script_form_ids).to eq([[form_id("/time_entries/bulk_edit?ids[]=#{entry.id}")]] * 3)
  end
end
