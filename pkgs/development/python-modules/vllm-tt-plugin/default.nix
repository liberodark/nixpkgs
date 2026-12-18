{
  lib,
  buildPythonPackage,
  fetchFromGitHub,
  gnugrep,
  python,
  pythonAtLeast,
  runCommand,
  setuptools,
  pyyaml,
  regex,
  pytestCheckHook,
  vllm,
}:

let
  supportedVllmVersions = [ "0.34.0" ];
in

buildPythonPackage (finalAttrs: {
  pname = "vllm-tt-plugin";
  version = "0.34.0-unstable-2026-12-18";
  pyproject = true;

  disabled = pythonAtLeast "3.14";

  src = fetchFromGitHub {
    owner = "tenstorrent";
    repo = "vllm-tt-plugin";
    rev = "3f99cc4be43396bb65e691c4d5597ab72b33129d";
    hash = "sha256-Wv6nU5tWZctbuSJ2O83JYf9pidlGlQSazZEKtqOp9lQ=";
  };

  postPatch = ''
    substituteInPlace pyproject.toml \
      --replace-fail "setuptools>=77.0.3,<81.0.0" "setuptools"
  '';

  build-system = [ setuptools ];

  dependencies = [
    pyyaml
    regex
  ];

  pythonImportsCheck = [ "vllm_tt_plugin" ];

  nativeCheckInputs = [
    pytestCheckHook
    vllm
  ];

  preCheck = ''
    export PYTHONPATH=$PWD/tests/host-stubs:$PYTHONPATH
  '';

  # Disable Hardware Tests
  disabledTestPaths = [ "tests/tt" ];

  passthru = {
    tests = {
      vllm-tt-plugin-can-be-loaded-by-vllm =
        runCommand "vllm-tt-plugin-can-be-loaded-by-vllm"
          {
            nativeBuildInputs = [
              gnugrep
              (python.withPackages (ps: [
                ps.vllm
                finalAttrs.finalPackage
              ]))
            ];
          }
          # Note that grepping vllm's output directly
          # would kill it prematurely when a match occurs,
          # hence redirect to a file, then grep.
          ''
            (
              set -x
              vllm --version >/tmp/vllm.log
              grep -qF -- '- tt -> vllm_tt_plugin.entrypoints:platform_plugin' /tmp/vllm.log
              touch $out
            )
          '';
    };
  };

  meta = {
    description = "Tenstorrent backend plugin for vLLM";
    homepage = "https://github.com/tenstorrent/vllm-tt-plugin";
    license = lib.licenses.asl20;
    teams = [ lib.teams.tenstorrent ];
    maintainers = with lib.maintainers; [ liberodark ];
    platforms = lib.platforms.linux;
    problems = lib.optionalAttrs (!lib.elem vllm.version supportedVllmVersions) {
      broken = {
        message = ''
          This version of vllm (${vllm.version}) is incompatible with vllm-tt-plugin.
          Supported versions: ${lib.concatStringsSep " " supportedVllmVersions}
        '';
      };
    };
  };
})
