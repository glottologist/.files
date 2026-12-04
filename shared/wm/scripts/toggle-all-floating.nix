{pkgs}:
pkgs.writeShellApplication {
  name = "toggle-all-floating";
  runtimeInputs = [pkgs.jq];
  text = builtins.readFile ./toggle-all-floating.sh;
}
