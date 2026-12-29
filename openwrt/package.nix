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
  sync-sing-box = writeShellApplication {
    name = "sync-sing-box.sh";
    text = builtins.readFile ./sync-sing-box.sh;
    runtimeInputs = [
      curl
      apk-tools
      yq
      jq
    ];
  };
  pythonEnv = python3.withPackages (
    ps: with ps; [
      requests
      pyyaml
    ]
  );
  sync_from_feed = writeShellApplication {
    name = "sync_from_feed.py";
    runtimeInputs = [
      pythonEnv
      apk-tools
    ];
    text = ''
      exec python3 ${./sync_from_feed.py} "$@"
    '';
  };
  sync = writeShellApplication {
    name = "openwrt-feed-sync";
    text = builtins.readFile ./sync.sh;
    runtimeInputs = [
      apk-tools
      sync-sing-box
      sync_from_feed
    ];
  };
in
sync
