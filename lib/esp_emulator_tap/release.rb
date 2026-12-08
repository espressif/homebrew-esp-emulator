# frozen_string_literal: true

require "json"

module EspEmulatorTap
  # Picks a native esp-emu tarball from GitHub Releases without pinning a
  # version in the formula. Stable tags only: vX.Y.Z. RCs, relay-v*, drafts
  # and GitHub pre-releases are ignored. Among remaining tags, the highest
  # Gem::Version wins so a later-published older tag cannot hide a newer one.
  module Release
    Error = Class.new(StandardError)

    USER = "espressif"
    REPO = "esp-emulator"
    STABLE_TAG = /^v(\d+\.\d+\.\d+)$/
    API = "https://api.github.com/repos/#{USER}/#{REPO}/releases?per_page=100"
    SHA256 = /\A[0-9a-f]{64}\z/i

    module_function

    def platform(macos:, arm:)
      if macos
        "aarch64-apple-darwin"
      elsif arm
        "aarch64-unknown-linux-gnu"
      else
        "x86_64-unknown-linux-gnu"
      end
    end

    def asset_name(version, platform)
      "esp-emu-#{version}-#{platform}.tar.gz"
    end

    def resolve(platform:, http:, releases: nil)
      raise Error, "platform is required" if platform.nil? || platform.empty?

      releases ||= JSON.parse(http.call(API))
      raise Error, "GitHub Releases response is not a list" unless releases.is_a?(Array)

      release = newest_stable(releases)
      raise Error, "No vX.Y.Z release in #{USER}/#{REPO}" if release.nil?

      version = release.fetch("tag_name").delete_prefix("v")
      name = asset_name(version, platform)
      asset = Array(release["assets"]).find { |row| row["name"] == name }
      raise Error, "#{release["tag_name"]} has no #{name}" if asset.nil?

      sha256 = checksum_for(asset, release, name, http)
      raise Error, "#{name} has no sha256 digest or SHA256SUMS entry" if sha256.nil?
      raise Error, "#{name} digest is not sha256: #{sha256}" unless sha256.match?(SHA256)

      url = asset["browser_download_url"]
      raise Error, "#{name} has no browser_download_url" if url.nil? || url.empty?

      {
        version: version,
        url:     url,
        sha256:  sha256.downcase,
        tag:     release["tag_name"],
        name:    name,
      }
    end

    def newest_stable(releases)
      releases
        .select { |row| stable?(row) }
        .max_by { |row| Gem::Version.new(row["tag_name"].delete_prefix("v")) }
    end

    def stable?(row)
      return false if row["draft"] || row["prerelease"]
      return false unless row["tag_name"].to_s.match?(STABLE_TAG)

      true
    end

    def checksum_for(asset, release, name, http)
      digest = asset["digest"].to_s.strip
      return digest.delete_prefix("sha256:").strip if digest.downcase.start_with?("sha256:")

      sums_asset = Array(release["assets"]).find { |row| row["name"] == "SHA256SUMS" }
      return if sums_asset.nil?

      url = sums_asset["browser_download_url"]
      raise Error, "SHA256SUMS has no browser_download_url" if url.nil? || url.empty?

      parse_sums(http.call(url))[name]
    end

    def parse_sums(text)
      sums = {}
      text.to_s.each_line do |line|
        stripped = line.strip
        next if stripped.empty? || stripped.start_with?("#")

        hash, file = stripped.split(/\s+/, 2)
        next if hash.nil? || file.nil?

        file = file.sub(/\A\*/, "").sub(%r{\A\./}, "")
        sums[File.basename(file)] = hash
      end
      sums
    end
  end
end
