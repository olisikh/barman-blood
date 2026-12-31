# Evaluation-only regression test; does not activate a launchd agent.
# nix eval --impure --expr 'let f = builtins.getFlake (toString ./.); in import ./nix/darwin-module-test.nix { pkgs = f.inputs.nixpkgs.legacyPackages.aarch64-darwin; }'
{ pkgs }:
let
  inherit (pkgs) lib;
  module = import ./darwin-module.nix {
    self.packages.${pkgs.stdenv.hostPlatform.system}.default = pkgs.hello;
  };
  mockDarwin = { ... }: {
    options = {
      system.primaryUser = lib.mkOption { type = lib.types.str; default = "tester"; };
      users.users = lib.mkOption { type = lib.types.attrs; default = { tester.home = "/Users/tester"; }; };
      environment.systemPackages = lib.mkOption { type = lib.types.listOf lib.types.package; default = [ ]; };
      environment.systemPath = lib.mkOption { type = lib.types.str; default = "/system-path"; };
      launchd.user.agents = lib.mkOption { type = lib.types.attrs; default = { }; };
      system.activationScripts.preActivation.text = lib.mkOption { type = lib.types.lines; default = ""; };
      system.activationScripts.postActivation.text = lib.mkOption { type = lib.types.lines; default = ""; };
    };
  };
  evaluate = config: (lib.evalModules { modules = [ mockDarwin module config ]; specialArgs = { inherit pkgs; }; }).config;
  values = {
    configFile = "/tmp/barman-custom/config.toml";
    logFile = "/tmp/barman-custom/barman.log";
    defaults.bar = { height = 37; displays = "all"; };
    displays = "active";
    updatePlugins = true;
  };
  modern = evaluate { services.barman = { enable = true; settings = values; }; };
  legacy = evaluate { services.barman = {
    enable = true;
    inherit (values) configFile logFile defaults displays;
    updatePluginsOnRebuild = values.updatePlugins;
  }; };
  defaults = evaluate { services.barman.enable = true; };
  disabled = evaluate { services.barman.enable = false; };
  conflict = builtins.tryEval (builtins.deepSeq (evaluate { services.barman = {
    configFile = "/tmp/old";
    settings.configFile = "/tmp/new";
  }; }).services.barman.settings.configFile true);
  expectedSeed = (pkgs.formats.toml { }).generate "barman-default.toml" {
    bar = { height = 37; displays = "active"; };
  };
  modernAgent = modern.launchd.user.agents.barman.serviceConfig;
  pre = modern.system.activationScripts.preActivation.text;
  post = modern.system.activationScripts.postActivation.text;
in
assert modern.services.barman.settings == values;
assert legacy.services.barman.settings == values;
assert legacy.launchd == modern.launchd;
assert legacy.system.activationScripts == modern.system.activationScripts;
assert builtins.elem values.configFile modernAgent.ProgramArguments;
assert modernAgent.StandardOutPath == values.logFile && modernAgent.StandardErrorPath == values.logFile;
assert lib.hasInfix "/tmp/barman-custom/default.toml" pre;
assert lib.hasInfix (builtins.unsafeDiscardStringContext (toString expectedSeed)) (builtins.unsafeDiscardStringContext pre);
assert lib.hasInfix "barman server restart" post;
assert !(lib.hasInfix "host_running" post);
assert lib.hasInfix "plugin update --config /tmp/barman-custom/config.toml" post;
assert defaults.services.barman.settings.configFile == "/Users/tester/.config/barman/config.toml";
assert defaults.services.barman.settings.logFile == "/Users/tester/Library/Logs/Barman/barman.log";
assert defaults.services.barman.settings.displays == "all";
assert defaults.services.barman.settings.updatePlugins == false;
assert !(lib.hasInfix "plugin update --config" defaults.system.activationScripts.postActivation.text);
assert !(lib.hasInfix "default.toml" defaults.system.activationScripts.preActivation.text);
assert disabled.launchd.user.agents == { };
assert !conflict.success;
true
