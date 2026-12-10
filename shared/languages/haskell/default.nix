{pkgs, ...}: {
  home.packages = with pkgs; [
    cabal-install # package manager
    cabal2nix # convert cabal projects to nix
    ghc
    haskell-language-server # haskell IDE (ships with ghcide)
    haskellPackages.ihaskell
    # haskellPackages.haskell-debug-adapter — 0.0.42.0 fails against nixpkgs 26.11's hie-bios.
    hlint
    hpack
    ormolu
    pandoc
    stack
  ];
}
