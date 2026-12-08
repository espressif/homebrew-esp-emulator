# frozen_string_literal: true

require "minitest/autorun"
require "json"
require_relative "../lib/esp_emulator_tap/release"

class ReleaseTest < Minitest::Test
  Release = EspEmulatorTap::Release
  DARWIN = "aarch64-apple-darwin"
  LINUX = "x86_64-unknown-linux-gnu"
  LINUX_ARM = "aarch64-unknown-linux-gnu"

  def test_platform_macos_is_always_apple_silicon
    assert_equal DARWIN, Release.platform(macos: true, arm: true)
    assert_equal DARWIN, Release.platform(macos: true, arm: false)
  end

  def test_platform_linux
    assert_equal LINUX_ARM, Release.platform(macos: false, arm: true)
    assert_equal LINUX, Release.platform(macos: false, arm: false)
  end

  def test_picks_current_stable
    got = resolve(releases(stable("v1.5.0")), platform: DARWIN)
    assert_equal "1.5.0", got[:version]
    assert_equal "v1.5.0", got[:tag]
    assert_equal "esp-emu-1.5.0-#{DARWIN}.tar.gz", got[:name]
    assert_match(%r{/v1\.5\.0/esp-emu-1\.5\.0-#{DARWIN}\.tar\.gz\z}, got[:url])
    assert_equal "a" * 64, got[:sha256]
  end

  def test_same_formula_follows_a_version_bump
    before = resolve(releases(stable("v1.5.0", sha: "5" * 64)), platform: DARWIN)
    after = resolve(releases(stable("v1.6.0", sha: "6" * 64), stable("v1.5.0", sha: "5" * 64)), platform: DARWIN)

    assert_equal "1.5.0", before[:version]
    assert_equal "1.6.0", after[:version]
    refute_equal before[:url], after[:url]
    refute_equal before[:sha256], after[:sha256]
  end

  def test_highest_semver_wins_even_if_older_tag_was_published_later
    got = resolve(
      releases(
        stable("v1.4.0", sha: "4" * 64),
        stable("v1.5.0", sha: "5" * 64),
        stable("v1.4.1", sha: "1" * 64),
      ),
      platform: DARWIN,
    )
    assert_equal "1.5.0", got[:version]
    assert_equal "5" * 64, got[:sha256]
  end

  def test_semver_compares_two_digit_minor
    got = resolve(releases(stable("v1.10.0"), stable("v1.9.0")), platform: DARWIN)
    assert_equal "1.10.0", got[:version]
  end

  def test_rc_after_stable_is_ignored
    got = resolve(
      releases(rc("v1.6.0-rc1"), rc("v1.6.0-rc.2"), stable("v1.5.0")),
      platform: DARWIN,
    )
    assert_equal "1.5.0", got[:version]
  end

  def test_stable_published_after_its_own_rcs
    got = resolve(
      releases(stable("v1.6.0"), rc("v1.6.0-rc2"), rc("v1.6.0-rc1"), stable("v1.5.0")),
      platform: DARWIN,
    )
    assert_equal "1.6.0", got[:version]
  end

  def test_rc_tag_shapes_are_all_skipped
    %w[v1.6.0-rc1 v1.6.0-rc.1 v1.6.0rc1 v1.6.0-beta.1 v1.6.0-alpha v1.6.0-pre].each do |tag|
      got = resolve(releases(rc(tag), stable("v1.5.0")), platform: DARWIN)
      assert_equal "1.5.0", got[:version], "should skip #{tag}"
    end
  end

  def test_tag_without_v_prefix_is_skipped
    got = resolve(
      releases(release("1.6.0", sha: "6" * 64), stable("v1.5.0")),
      platform: DARWIN,
    )
    assert_equal "1.5.0", got[:version]
  end

  def test_incomplete_semver_is_skipped
    got = resolve(
      releases(release("v1.6", sha: "6" * 64), release("v1", sha: "1" * 64), stable("v1.5.0")),
      platform: DARWIN,
    )
    assert_equal "1.5.0", got[:version]
  end

  def test_four_part_tag_is_skipped
    got = resolve(releases(release("v1.5.0.1", sha: "f" * 64), stable("v1.5.0")), platform: DARWIN)
    assert_equal "1.5.0", got[:version]
  end

  def test_relay_tag_is_skipped_even_when_newest
    got = resolve(
      releases(release("relay-v2.1.0", sha: "r" * 64), stable("v1.5.0")),
      platform: DARWIN,
    )
    assert_equal "1.5.0", got[:version]
  end

  def test_github_latest_being_a_relay_does_not_matter
    # /releases/latest would return relay-v2.0.0; we scan the list instead.
    got = resolve(
      releases(release("relay-v2.0.0", sha: "r" * 64), rc("v1.6.0-rc1"), stable("v1.4.0"), stable("v1.5.0")),
      platform: DARWIN,
    )
    assert_equal "1.5.0", got[:version]
  end

  def test_draft_is_skipped
    got = resolve(
      releases(stable("v1.6.0", draft: true), stable("v1.5.0")),
      platform: DARWIN,
    )
    assert_equal "1.5.0", got[:version]
  end

  def test_prerelease_flag_skips_even_a_stable_looking_tag
    got = resolve(
      releases(stable("v1.6.0", prerelease: true), stable("v1.5.0")),
      platform: DARWIN,
    )
    assert_equal "1.5.0", got[:version]
  end

  def test_rc_with_prerelease_false_still_skipped_by_tag
    got = resolve(
      releases(release("v1.6.0-rc1", sha: "c" * 64, prerelease: false), stable("v1.5.0")),
      platform: DARWIN,
    )
    assert_equal "1.5.0", got[:version]
  end

  def test_only_rcs_raises
    error = assert_raises(Release::Error) do
      resolve(releases(rc("v1.6.0-rc1"), rc("v1.6.0-rc2")), platform: DARWIN)
    end
    assert_match(/No vX\.Y\.Z release/, error.message)
  end

  def test_only_relay_raises
    error = assert_raises(Release::Error) do
      resolve(releases(release("relay-v2.0.0", sha: "r" * 64)), platform: DARWIN)
    end
    assert_match(/No vX\.Y\.Z release/, error.message)
  end

  def test_empty_releases_raises
    error = assert_raises(Release::Error) { resolve([], platform: DARWIN) }
    assert_match(/No vX\.Y\.Z release/, error.message)
  end

  def test_non_array_payload_raises
    http = ->(_url) { '{"message":"Not Found"}' }
    error = assert_raises(Release::Error) do
      Release.resolve(platform: DARWIN, http: http)
    end
    assert_match(/not a list/, error.message)
  end

  def test_blank_platform_raises
    error = assert_raises(Release::Error) do
      Release.resolve(platform: "", http: ->(_) { "[]" }, releases: [])
    end
    assert_match(/platform is required/, error.message)
  end

  def test_linux_x86_64_asset
    got = resolve(releases(stable("v1.5.0")), platform: LINUX)
    assert_equal "esp-emu-1.5.0-#{LINUX}.tar.gz", got[:name]
    assert_match(/x86_64-unknown-linux-gnu/, got[:url])
  end

  def test_linux_arm64_asset
    got = resolve(releases(stable("v1.5.0")), platform: LINUX_ARM)
    assert_equal "esp-emu-1.5.0-#{LINUX_ARM}.tar.gz", got[:name]
  end

  def test_missing_platform_asset_raises
    rel = stable("v1.5.0")
    rel["assets"].reject! { |a| a["name"].include?(DARWIN) }
    error = assert_raises(Release::Error) { resolve(releases(rel), platform: DARWIN) }
    assert_match(/has no esp-emu-1\.5\.0-#{DARWIN}\.tar\.gz/, error.message)
  end

  def test_wasm_and_examples_are_not_selected
    got = resolve(releases(stable("v1.5.0")), platform: DARWIN)
    refute_match(/wasm|examples/, got[:name])
  end

  def test_digest_is_preferred_over_sha256sums
    rel = stable("v1.5.0", sha: "d" * 64)
    rel["assets"] << sums_asset
    http = http_for(releases(rel), sums: "#{('s' * 64)}  esp-emu-1.5.0-#{DARWIN}.tar.gz\n")
    got = Release.resolve(platform: DARWIN, http: http, releases: releases(rel))
    assert_equal "d" * 64, got[:sha256]
  end

  def test_falls_back_to_sha256sums_when_digest_missing
    rel = stable("v1.5.0")
    darwin = rel["assets"].find { |a| a["name"].include?(DARWIN) }
    darwin.delete("digest")
    rel["assets"] << sums_asset
    sums = <<~SUMS
      #{'b' * 64}  esp-emu-1.5.0-#{LINUX}.tar.gz
      #{'c' * 64}  esp-emu-1.5.0-#{DARWIN}.tar.gz
    SUMS
    got = Release.resolve(platform: DARWIN, http: http_for(releases(rel), sums: sums), releases: releases(rel))
    assert_equal "c" * 64, got[:sha256]
  end

  def test_sha256sums_binary_star_prefix_and_dot_slash
    rel = stable("v1.5.0")
    rel["assets"].each { |a| a.delete("digest") }
    rel["assets"] << sums_asset
    sums = "# comment\n#{('e' * 64)} *./esp-emu-1.5.0-#{DARWIN}.tar.gz\n"
    got = Release.resolve(platform: DARWIN, http: http_for(releases(rel), sums: sums), releases: releases(rel))
    assert_equal "e" * 64, got[:sha256]
  end

  def test_sha256sums_without_this_platform_raises
    rel = stable("v1.5.0")
    rel["assets"].each { |a| a.delete("digest") }
    rel["assets"] << sums_asset
    sums = "#{'f' * 64}  esp-emu-1.5.0-wasm.tar.gz\n"
    error = assert_raises(Release::Error) do
      Release.resolve(platform: DARWIN, http: http_for(releases(rel), sums: sums), releases: releases(rel))
    end
    assert_match(/has no sha256/, error.message)
  end

  def test_sha512_digest_is_not_used
    rel = stable("v1.5.0")
    rel["assets"].find { |a| a["name"].include?(DARWIN) }["digest"] = "sha512:#{'a' * 128}"
    rel["assets"] << sums_asset
    sums = "#{'c' * 64}  esp-emu-1.5.0-#{DARWIN}.tar.gz\n"
    got = Release.resolve(platform: DARWIN, http: http_for(releases(rel), sums: sums), releases: releases(rel))
    assert_equal "c" * 64, got[:sha256]
  end

  def test_digest_is_normalized_to_lowercase
    rel = stable("v1.5.0", sha: "AB" * 32)
    got = resolve(releases(rel), platform: DARWIN)
    assert_equal "ab" * 32, got[:sha256]
  end

  def test_short_digest_raises
    rel = stable("v1.5.0", sha: "deadbeef")
    error = assert_raises(Release::Error) { resolve(releases(rel), platform: DARWIN) }
    assert_match(/not sha256/, error.message)
  end

  def test_missing_browser_download_url_raises
    rel = stable("v1.5.0")
    rel["assets"].find { |a| a["name"].include?(DARWIN) }.delete("browser_download_url")
    error = assert_raises(Release::Error) { resolve(releases(rel), platform: DARWIN) }
    assert_match(/browser_download_url/, error.message)
  end

  def test_uses_browser_download_url_not_api_url
    rel = stable("v1.5.0")
    asset = rel["assets"].find { |a| a["name"].include?(DARWIN) }
    asset["url"] = "https://api.github.com/repos/espressif/esp-emulator/releases/assets/1"
    got = resolve(releases(rel), platform: DARWIN)
    refute_match(%r{api\.github\.com}, got[:url])
    assert_match(%r{github\.com/espressif/esp-emulator/releases/download/}, got[:url])
  end

  def test_http_is_used_to_load_releases_when_not_passed
    payload = releases(stable("v1.5.0"))
    http = lambda do |url|
      assert_equal Release::API, url
      JSON.pretty_generate(payload)
    end
    got = Release.resolve(platform: DARWIN, http: http)
    assert_equal "1.5.0", got[:version]
  end

  def test_formula_code_path_survives_1_5_to_1_6_to_1_7
    %w[1.5.0 1.6.0 1.7.0].inject(nil) do |previous, ver|
      got = resolve(releases(stable("v#{ver}", sha: ver.delete(".").ljust(64, "0"))), platform: DARWIN)
      assert_equal ver, got[:version]
      assert_includes got[:url], "v#{ver}/esp-emu-#{ver}-"
      refute_equal previous&.fetch(:sha256), got[:sha256] if previous
      got
    end
  end

  def test_does_not_pick_asset_from_a_different_version_on_the_same_release
    rel = stable("v1.5.0")
    rel["assets"] << native_asset("1.6.0", DARWIN, "6" * 64)
    got = resolve(releases(rel), platform: DARWIN)
    assert_equal "1.5.0", got[:version]
    assert_equal "a" * 64, got[:sha256]
  end

  private

  def resolve(payload, platform:)
    Release.resolve(platform: platform, http: http_for(payload), releases: payload)
  end

  def http_for(payload, sums: nil)
    lambda do |url|
      if url.include?("/releases?") || url.end_with?("/releases")
        JSON.pretty_generate(payload)
      elsif url.end_with?("/SHA256SUMS")
        sums or raise "SHA256SUMS fetched unexpectedly: #{url}"
      else
        raise "unexpected url #{url}"
      end
    end
  end

  def releases(*rows)
    rows
  end

  def stable(tag, sha: "a" * 64, draft: false, prerelease: false)
    version = tag.delete_prefix("v")
    release(
      tag,
      sha: sha,
      draft: draft,
      prerelease: prerelease,
      extras: [
        native_asset(version, LINUX, "b" * 64),
        native_asset(version, LINUX_ARM, "c" * 64),
        named_asset("esp-emu-#{version}-wasm.tar.gz", "w" * 64),
        named_asset("esp-emu-#{version}-examples.tar.gz", "x" * 64),
      ],
    )
  end

  def rc(tag)
    release(tag, sha: "c" * 64, prerelease: true)
  end

  def release(tag, sha:, draft: false, prerelease: false, extras: [])
    version = tag.sub(/\Arelay-v/, "").sub(/\Av/, "")
    {
      "tag_name"    => tag,
      "draft"       => draft,
      "prerelease"  => prerelease,
      "assets"      => [native_asset(version, DARWIN, sha), *extras],
    }
  end

  def native_asset(version, platform, sha)
    named_asset(Release.asset_name(version, platform), sha)
  end

  def named_asset(name, sha)
    {
      "name"                 => name,
      "digest"               => "sha256:#{sha}",
      "url"                  => "https://api.github.com/repos/espressif/esp-emulator/releases/assets/#{name.hash.abs}",
      "browser_download_url" => "https://github.com/espressif/esp-emulator/releases/download/v#{name[/\d+\.\d+\.\d+/]}/#{name}",
    }
  end

  def sums_asset
    {
      "name"                 => "SHA256SUMS",
      "browser_download_url" => "https://github.com/espressif/esp-emulator/releases/download/v1.5.0/SHA256SUMS",
    }
  end
end
