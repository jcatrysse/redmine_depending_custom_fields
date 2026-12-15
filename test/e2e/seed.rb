# Plugin data for the e2e server, run by .codex/start_server.sh after the
# generic seed (.codex/e2e/seed.rb). Idempotent.
#
#   editor   member of e2e-project with every permission except
#            :manage_project_custom_field_configuration, so Project > Settings
#            opens but the custom field configuration tab must not be there
#   E2E colour (list) and E2E size (key/value list), issue fields for all
#            projects, so the tab has something to show

User.current = User.find_by(login: 'admin')
password = ENV.fetch('RMP_USER_PASSWORD', ENV.fetch('RMP_ADMIN_PASSWORD', 'Redmine7Test!'))

editor = User.find_by(login: 'editor') ||
         User.new(login: 'editor', firstname: 'Editor', lastname: 'E2E', mail: 'editor@example.net')
editor.password = editor.password_confirmation = password
editor.must_change_passwd = false
editor.status = User::STATUS_ACTIVE
editor.save!(validate: false)

role = Role.find_by(name: 'E2E without CF configuration') ||
       Role.new(name: 'E2E without CF configuration', assignable: true)
role.permissions = Redmine::AccessControl.permissions.reject(&:public?).map(&:name) -
                   [:manage_project_custom_field_configuration]
role.save!

project = Project.find_by!(identifier: 'e2e-project')
Member.create!(principal: editor, project: project, roles: [role]) unless
  Member.where(user_id: editor.id, project_id: project.id).exists?

unless IssueCustomField.exists?(name: 'E2E colour')
  IssueCustomField.create!(name: 'E2E colour', field_format: 'list', possible_values: %w[Red Green Blue],
                           is_for_all: true, trackers: Tracker.all)
end
unless IssueCustomField.exists?(name: 'E2E size')
  size = IssueCustomField.create!(name: 'E2E size', field_format: 'enumeration', is_for_all: true,
                                  trackers: Tracker.all)
  %w[Small Medium Large].each_with_index do |n, i|
    CustomFieldEnumeration.create!(custom_field_id: size.id, name: n, position: i + 1, active: true)
  end
end

puts "Plugin seed: editor, role #{role.name}, fields #{IssueCustomField.where(name: ['E2E colour', 'E2E size']).pluck(:name).join(', ')}"

# Depending parent/child fields for the context menu wizard (test/e2e/wizard_menu.mjs).
# Synthetic data: "Hardware (Parent)" with a single-select child "Model" and a
# multi-select pair "Region (Parent)" / "Site".
def e2e_dcf_field(name, values, parent: nil, multiple: false)
  cf = IssueCustomField.find_by(name: name)
  return cf if cf

  cf = IssueCustomField.new(name: name, field_format: 'depending_list', possible_values: values,
                            is_for_all: true, multiple: multiple, trackers: Tracker.all)
  cf.parent_custom_field_id = parent.id if parent
  cf.save!
  cf
end

hardware = e2e_dcf_field('Hardware (Parent)', %w[Laptop Phone Printer])
model = e2e_dcf_field('Model', %w[L-100 L-200 P-10 P-20 X-1], parent: hardware)
model.update!(value_dependencies: { 'Laptop' => %w[L-100 L-200], 'Phone' => %w[P-10 P-20], 'Printer' => %w[X-1] })
region = e2e_dcf_field('Region (Parent)', %w[North South], multiple: true)
site = e2e_dcf_field('Site', %w[N-1 N-2 S-1], parent: region, multiple: true)
site.update!(value_dependencies: { 'North' => %w[N-1 N-2], 'South' => %w[S-1] })
Rails.cache.delete('depending_custom_fields/mapping')
puts "Wizard seed: #{[hardware, model, region, site].map(&:name).join(', ')}"
