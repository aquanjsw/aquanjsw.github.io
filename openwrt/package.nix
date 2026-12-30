{
  curl,
  writeShellApplication,
  apk-tools,
  jq,
  yq,
  python3,
  ...
}:
let
  pythonEnv = python3.withPackages (
    ps: with ps; [
      pyyaml
    ]
  );
  to_mkpkg_opts = writeShellApplication {
    name = "to_mkpkg_opts.py";
    runtimeInputs = [
      pythonEnv
    ];
    text = ''
      exec python3 ${./to_mkpkg_opts.py} "$@"
    '';
  };
  sync_sing-box = writeShellApplication {
    name = "sync_sing-box.sh";
    text = builtins.readFile ./sync_sing-box.sh;
    runtimeInputs = [
      curl
      apk-tools
      yq
      jq
      to_mkpkg_opts
    ];
    # bashOptions = [ "-x" ];
  };
  sync_from_feed = writeShellApplication {
    name = "sync_from_feed.sh";
    runtimeInputs = [
      curl
      apk-tools
      yq
    ];
    text = builtins.readFile ./sync_from_feed.sh;
    excludeShellChecks = [ "SC2034" ];
  };
  sync = writeShellApplication {
    name = "openwrt-feed-sync";
    text = builtins.readFile ./sync.sh;
    runtimeInputs = [
      apk-tools
      sync_sing-box
      sync_from_feed
    ];
  };
in
sync
