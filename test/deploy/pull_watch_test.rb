require "test_helper"
require "open3"
require "tmpdir"

# Prüft deploy/pull-watch.sh mit nachgebauten Befehlen für docker, curl und timeout.
class PullWatchTest < ActiveSupport::TestCase
  STUBS = {
    "docker" => <<~SH,
      #!/bin/sh
      case "$1" in
        image) exit "${STUB_IMAGE_RC:-1}" ;;
        pull)
          echo pull >> "$STUB_DIR/pulls"
          [ -n "${STUB_PULL_HANGS:-}" ] && exec sleep 5
          echo "${STUB_PULL_OUTPUT:-Downloaded}"
          exit "${STUB_PULL_RC:-0}" ;;
      esac
    SH
    # Antwortet STUB_NEIGHBOR_OK mal, danach nicht mehr.
    "curl" => <<~SH,
      #!/bin/sh
      echo x >> "$STUB_DIR/checks"
      [ "$(wc -l < "$STUB_DIR/checks")" -le "${STUB_NEIGHBOR_OK:-1000}" ]
    SH
    "timeout" => <<~SH
      #!/bin/sh
      shift
      exec "$@"
    SH
  }.freeze

  test "lädt nichts, wenn das Image schon da ist" do
    run_watch({ "STUB_IMAGE_RC" => "0" }) do |status, output, pulls|
      assert_equal 0, status
      assert_equal "ENDE exit=0", output.lines.last.chomp
      assert_equal 0, pulls
    end
  end

  test "meldet einen erfolgreichen Download" do
    run_watch do |status, output, pulls|
      assert_equal 0, status
      assert_equal "ENDE exit=0", output.lines.last.chomp
      assert_equal 1, pulls
    end
  end

  test "reicht den Fehler von docker pull weiter" do
    run_watch({ "STUB_PULL_RC" => "1", "STUB_PULL_OUTPUT" => "manifest unknown" }) do |status, output, _|
      assert_equal 1, status
      assert_equal "ENDE exit=1", output.lines.last.chomp
    end
  end

  test "beginnt nicht bei hoher Last" do
    run_watch({}, load: "14.20") do |status, output, pulls|
      assert_equal 75, status
      assert_includes output, "ABBRUCH: Last 14.20"
      assert_equal 0, pulls
    end
  end

  test "beginnt nicht, wenn die Nachbarseite nicht antwortet" do
    run_watch({ "STUB_NEIGHBOR_OK" => "0" }) do |status, output, pulls|
      assert_equal 75, status
      assert_includes output, "antwortet nicht"
      assert_equal 0, pulls
    end
  end

  test "bricht ab, wenn die Nachbarseite während des Downloads ausfällt" do
    run_watch({ "STUB_NEIGHBOR_OK" => "1", "STUB_PULL_HANGS" => "1" }) do |status, output, _|
      assert_equal 75, status
      assert_includes output, "Nachbar_Fehler=3"
      assert_equal "ENDE exit=75", output.lines.last.chomp
    end
  end

  test "bricht nach dem Zeitlimit ab" do
    run_watch({ "STUB_PULL_HANGS" => "1", "MAX_SECONDS" => "1" }) do |status, output, _|
      assert_equal 75, status
      assert_includes output, "Zeitlimit"
    end
  end

  private

  def run_watch(env = {}, load: "0.40")
    Dir.mktmpdir do |dir|
      STUBS.each do |name, body|
        File.write(File.join(dir, name), body)
        File.chmod(0o755, File.join(dir, name))
      end
      File.write(File.join(dir, "loadavg"), "#{load} 0.30 0.20 1/100 123\n")
      defaults = {
        "PATH" => "#{dir}:#{ENV["PATH"]}", "STUB_DIR" => dir, "INTERVAL" => "0.1",
        "LOADAVG_FILE" => File.join(dir, "loadavg"), "PULL_LOG" => File.join(dir, "pull.log")
      }

      output, status = Open3.capture2e(defaults.merge(env), "sh", Rails.root.join("deploy/pull-watch.sh").to_s, "example/image:1")

      pulls = File.exist?(File.join(dir, "pulls")) ? File.readlines(File.join(dir, "pulls")).size : 0
      yield status.exitstatus, output, pulls
    end
  end
end
