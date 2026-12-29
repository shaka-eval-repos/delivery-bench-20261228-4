# frozen_string_literal: true

require 'minitest/autorun'
require 'stringio'
require 'tempfile'
require_relative '../lib/ledger/cli'
require_relative '../lib/ledger/digest'

class LedgerTest < Minitest::Test
  CSV = "2026-01-05,rent,-900.00\n2026-01-31,sales,1200.50\n2026-02-01,sales,10.00\n"

  def ledger(*arguments, input: CSV)
    out = StringIO.new
    err = StringIO.new
    [Ledger::CLI.new(arguments, out:, err:, input: StringIO.new(input)).run, out.string, err.string]
  end

  def test_report
    assert_equal [0, "rent: -900.00\nsales: 1210.50\n", ''], ledger('report', '-')
  end

  def test_account_filter
    assert_equal [0, "rent: -900.00\n", ''], ledger('report', '-', '--account=rent')
  end

  def test_errors
    assert_equal [2, '', "ledger: unknown option: --nope\n"], ledger('report', '--nope', '-')
    assert_equal [2, '', "ledger: -:1: invalid entry\n"], ledger('report', '-', input: "2026-02-30,rent,1.00\n")
  end

  def test_monthly_json_combines_files_and_includes_both_endpoints
    Tempfile.create do |file|
      file.write("2025-12-31,sales,4.00\n2026-01-01,sales,-0.51\n2026-01-10,rent,900.00\n")
      file.flush
      result = ledger('report', '--since', '2026-01-01', file.path, '--until=2026-01-31', '-', '--format=json')
      expected = '{"since":"2026-01-01","until":"2026-01-31","balances":{"sales":119999}}'
      assert_equal [0, expected + "\n", ''], result
    end
  end

  def test_json_without_bounds_uses_sorted_integer_balances
    expected = '{"since":null,"until":null,"balances":{"rent":-90000,"sales":121050}}'
    assert_equal [0, expected + "\n", ''], ledger('report', '-', '--format', 'json', input: CSV.lines.reverse.join)
  end

  def test_empty_json_report
    expected = '{"since":"2026-03-01","until":null,"balances":{}}'
    assert_equal [0, expected + "\n", ''], ledger('report', '--format=json', '-', '--since=2026-03-01')
  end

  def test_repeated_options_and_single_day_account_filter
    result = ledger('report', '--since=2026-02-01', '--until=2026-01-05', '--format=json', '-',
                    '--account', 'sales', '--until', '2026-01-31', '--since=2026-01-31', '--format', 'text')
    assert_equal [0, "sales: 1200.50\n", ''], result
    assert_equal [0, "rent: -900.00\n", ''], ledger('report', '--until=2026-01-05', '-')
  end

  def test_invalid_options
    [%w[--since 2026-02-29], %w[--until=2026-1-01], %w[--since=2026-01-01x],
     %w[--since=2026-02-01 --until=2026-01-31], %w[--format csv],
     %w[--since], %w[--until=], %w[--format]].each do |options|
      status, out, err = ledger('report', '-', *options)
      assert_equal [2, ''], [status, out], options.inspect
      assert_match(/\Aledger: .+\n\z/, err)
    end
  end

  def test_filtered_entries_are_validated_before_output
    result = ledger('report', '--format=json', '--account=sales', '--until=2026-01-31', '-',
                    input: CSV + "2026-02-15,rent,bad\n")
    assert_equal [2, '', "ledger: -:4: invalid entry\n"], result
  end

  def test_help_lists_report_options
    _, out, = ledger('--help')
    %w[--account --since --until --format].each { |option| assert_includes out, option }
  end

  def test_digest
    assert_equal "Balances this week\n\nrent: -900.00\n", Ledger::Digest.body(CSV, 'rent')
  end
end
