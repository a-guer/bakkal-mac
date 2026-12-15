# Prints the JSON representation of the casks in the `keceli/magaza` tap — and
# only that tap. If the tap is not installed it prints `[]`.
#
# Deliberate choice: this script reads cask metadata WITHOUT tap trust.
# - Bakkal runs it only after `brew tap-info --json keceli/magaza` showed the
#   tap installed with a store remote (`komutIzinli`): never for any other tap,
#   never for a GitHub remote.
# - Brew 6+ enforces tap trust in `FromPathLoader` via
#   `Homebrew::Trust.require_trusted_cask!` (raises `UntrustedTapError`), so
#   without trust a fresh store would list nothing. The method is no-op'd for
#   the duration of this script only; it loads cask files to read them and
#   installs nothing.
# - Installs keep Homebrew's trust: `brew install --cask keceli/magaza/<token>`
#   trusts that one cask itself (CI finding, Homebrew 7); the "Mağazaya
#   güven" button (Task 5) runs `brew trust --tap keceli/magaza` for the tap.

# Suppress all warnings and logs
$stderr.reopen(File.new("/dev/null", "w"))

require "trust"
class << Homebrew::Trust
  def require_trusted_cask!(*); end
end

tap = Tap.fetch("keceli/magaza")

casks = if tap.installed?
  tap.cask_files.filter_map do |cask_file|
    cask = Cask::CaskLoader::FromPathLoader.new(cask_file).load(config: nil)
    # `FromPathLoader` doesn't construct the cask through a Tap, so `to_h`
    # may emit `tap: nil` / omit `full_token`. Inject them from the outer
    # scope so the CaskDTO can decode the entry.
    #
    # `to_h` has *string* keys. Adding symbol keys (`hash[:tap]`, as upstream
    # did) makes the hash hold both "tap" and :tap, and the JSON shipped with
    # Homebrew 7's portable Ruby 4 raises "detected duplicate key" on that —
    # the script then exits 1 and the catalog is empty (CI, Homebrew 7.0.20).
    hash = cask.to_h.transform_keys(&:to_s)
    hash["tap"] = tap.name
    hash["full_token"] = "#{tap.name}/#{cask.token}"
    hash
  rescue
    nil
  end
else
  []
end

puts JSON.pretty_generate(casks)
