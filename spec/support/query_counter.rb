# frozen_string_literal: true

# Counting helpers for performance assertions. The specs assert invariance ("the
# same number of queries with 3 or 300 values") or a difference against a
# baseline, never absolute wall-clock times. Statements on the sessions table are
# left out: some Redmine installations keep the sessions in the database. So are
# query cache hits of another plugin's own code (a patch on a core method): they
# reach no database and are not this plugin's statements.
module DcfQueryCounter
  IGNORED = /\A(?:SCHEMA|CACHE|TRANSACTION)\z/

  # Counts the YAML deserializations of serialized store columns (format_store)
  # and records their inputs while a payload log is set.
  module YamlLoadSpy
    def load(yaml)
      counter = Thread.current[:dcf_yaml_loads]
      counter[0] += 1 if counter
      # Records the YAML payloads for the check of
      # spec/requests/issue_form_contract_spec.rb.
      log = Thread.current[:dcf_yaml_payloads]
      log << yaml if log
      super
    end
  end

  # Whether the nearest application frame of +locations+ is code of another
  # plugin.
  def dcf_other_plugin?(locations)
    root = Rails.root.join('plugins').to_s
    own = [File.expand_path('../..', __dir__), File.join(root, 'redmine_depending_custom_fields')]
    path = locations.map { |location| location.path.to_s }.find { |file| file.start_with?(Rails.root.to_s, *own) }
    path.to_s.start_with?("#{root}/") && own.none? { |dir| path.start_with?("#{dir}/") }
  end

  # Number of SQL statements the block runs (schema, cache and transaction
  # statements excluded).
  def dcf_count_queries(&)
    count = 0
    callback = lambda do |*, payload|
      next if payload[:cached] && dcf_other_plugin?(caller_locations)

      count += 1 unless payload[:name].to_s.match?(IGNORED) || payload[:sql].to_s.match?(/\A\s*(?:BEGIN|COMMIT|ROLLBACK|SAVEPOINT|RELEASE|\S+ (?:INTO |FROM )?["`]?sessions\b)/i)
    end
    ActiveSupport::Notifications.subscribed(callback, 'sql.active_record', &)
    count
  end

  # Number of ActiveRecord::Store::IndifferentCoder#load calls in the block.
  def dcf_count_yaml_loads
    previous = Thread.current[:dcf_yaml_loads]
    Thread.current[:dcf_yaml_loads] = [0]
    yield
    Thread.current[:dcf_yaml_loads][0]
  ensure
    Thread.current[:dcf_yaml_loads] = previous
  end

  # Records the YAML payloads for the check of
  # spec/requests/issue_form_contract_spec.rb. The YAML strings
  # ActiveRecord::Store::IndifferentCoder#load received in the block, blank
  # inputs (Rails 7.1+ also passes them) left out.
  def dcf_yaml_payloads
    previous = Thread.current[:dcf_yaml_payloads]
    log = []
    Thread.current[:dcf_yaml_payloads] = log
    yield
    log.reject { |yaml| yaml.to_s.strip.empty? }
  ensure
    Thread.current[:dcf_yaml_payloads] = previous
  end

  # Extra queries the plugin adds: queries(with) - queries(without).
  def dcf_plugin_overhead(with:, without:)
    dcf_count_queries(&with) - dcf_count_queries(&without)
  end
end

ActiveRecord::Store::IndifferentCoder.prepend(DcfQueryCounter::YamlLoadSpy)

RSpec.configure do |config|
  config.include DcfQueryCounter
end
