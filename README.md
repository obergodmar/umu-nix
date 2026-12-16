# Home Manager UMU runtime

Import `homeManagerModules.default`. In the consuming Home Manager configuration, declare `programs.umu.prefixes.<prefix>.path` and one or more `programs.<command>.executable` entries under that prefix. Paths to executables are relative to its Wine C: drive. Every command gets a desktop entry and a user service. Enable `autoStart` per program to start it with the graphical session.

Prefix options select the Proton package, UMU game ID, environment, optional outer command and DPI. DPI defaults to `"auto"` for every prefix and follows the primary enabled KDE display scale. If detection fails, the current prefix DPI is preserved. Set `dpi` to an integer for a fixed value or to `null` to leave it unmanaged. Use environment variables for DXVK, Wine diagnostics and DLL overrides. Proton provides the Windows runtime and graphics DLLs. Prefixes and application data are created at launch and persist across Home Manager generations.

Program options select a title, categories, arguments, optional installer derivation and installer arguments. Set `launchAfterInstall` for unattended setup or `reinstallOnChange` to re-run a changed pinned installer. Setup must create the declared executable. Programs sharing a prefix use one nonblocking lock.

Use the generated command with `--print-prefix`, `--install`, or `--winecfg`. Plain invocation installs a missing executable or launches an installed one. UMU can download its Linux runtime on first use.

Run `devenv shell -- umu-check` for formatting, lint and mocked runtime checks.
