{
  lib,
  buildNpmPackage,
  fetchurl,
  autoPatchelfHook,
  libxcb,
  stdenv,
  jq,
  nodejs,
}:

# Kimi Code CLI (Moonshot AI), not in nixpkgs. The npm tarball already ships
# the bundled dist/, so nothing is compiled; only the three runtime
# dependencies are installed. package-lock.json is generated from the
# tarball's package.json with devDependencies, scripts and imports removed
# (they reference the monorepo and are not needed at runtime).
#
# To update: bump version and hash, then regenerate the lock:
#   tar xzf kimi-code-<v>.tgz && cd package
#   jq 'del(.devDependencies, .scripts, .imports)' package.json > p && mv p package.json
#   npm install --package-lock-only --ignore-scripts
# and set npmDepsHash to the value the build reports.
buildNpmPackage rec {
  pname = "kimi-code";
  version = "2.6.2";

  src = fetchurl {
    url = "https://registry.npmjs.org/@moonshot-ai/kimi-code/-/kimi-code-${version}.tgz";
    hash = "sha256-i2M3SXlZHMwAqebdtyKyrWIpDueCY/R8dhyPae0vRNM=";
  };
  sourceRoot = "package";

  postPatch = ''
    ${lib.getExe jq} 'del(.devDependencies, .scripts, .imports)' package.json > package.json.new
    mv package.json.new package.json
    cp ${./package-lock.json} package-lock.json
  '';

  # native/linux-platform-x11.node (X11 clipboard/screen helpers) links libxcb.
  nativeBuildInputs = [ autoPatchelfHook ];
  buildInputs = [ libxcb stdenv.cc.cc.lib ];
  autoPatchelfIgnoreMissingDeps = [ "libc.musl-x86_64.so.1" ];

  npmDepsHash = "sha256-+tziroY9Uqfs55WfoyhEkB15X7A5Hyq3bOKa4PrRxrY=";
  inherit nodejs;
  dontNpmBuild = true;
  # postinstall only renames a legacy Python `kimi` shim on global installs.
  npmFlags = [ "--ignore-scripts" ];

  meta = {
    description = "Kimi Code CLI, a terminal coding agent by Moonshot AI";
    homepage = "https://github.com/MoonshotAI/kimi-code";
    license = lib.licenses.mit;
    mainProgram = "kimi";
    platforms = lib.platforms.linux;
  };
}
