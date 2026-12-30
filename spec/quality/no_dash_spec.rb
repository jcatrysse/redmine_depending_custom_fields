# frozen_string_literal: true

require_relative '../rails_helper'

# No en dash or em dash characters in the locale files users read.
RSpec.describe 'User-facing texts' do
  root = File.expand_path('../..', __dir__)
  Dir[File.join(root, 'config/locales/*.yml')].each do |file|
    it "#{File.basename(file)} contains no en dash or em dash" do
      offending = File.readlines(file, encoding: 'UTF-8').each_with_index.select do |line, _|
        line.match?(/[\u2013\u2014]/)
      end
      expect(offending.map { |line, index| "#{index + 1}: #{line.strip}" }).to eq([])
    end
  end
end
