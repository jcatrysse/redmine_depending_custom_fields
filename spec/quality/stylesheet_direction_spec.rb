# frozen_string_literal: true

require_relative '../rails_helper'

RSpec.describe 'Plugin stylesheets' do
  root = File.expand_path('../..', __dir__)
  sheets = Dir[File.join(root, 'assets/stylesheets/*.css')]

  sheets.each do |sheet|
    it "#{File.basename(sheet)} uses no physical left or right margin, padding or float" do
      css = File.read(sheet).gsub(%r{/\*.*?\*/}m, '')
      physical = css.scan(/(?:margin|padding|border)-(?:left|right)\s*:|float\s*:\s*(?:left|right)|text-align\s*:\s*(?:left|right)/)
      expect(physical).to eq([])
    end
  end

  it 'keeps elements of the dependency editor with the hidden attribute hidden' do
    css = File.read(File.join(root, 'assets/stylesheets/dcf_dependency_editor.css'))
    expect(css).to match(/\.dcf-dep-editor \[hidden\]\s*\{\s*display:\s*none\s*!important;\s*\}/)
  end
end
