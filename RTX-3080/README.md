# RTX-3080 — Rollback-Archiv

> [!WARNING]
> **Nur für diese konkrete Maschine.** Diese EFI-Dateien, der State und die
> BCD-Sicherungen gehören zu einem Gigabyte Z590 UD AC (BIOS F11b) mit einer
> RTX 3080 10 GB LHR. Die EFI-Dateien enthalten lokale Partitions- und Boot-IDs.
> Sie dürfen **nicht** auf einem anderen Computer verwendet werden.
>
> Dieses Repository ist öffentlich. Der Ordner wird auf ausdrücklichen Wunsch
> des Eigentümers versioniert. Es sind keine NVIDIA-Firmware-Assets, keine
> Windows-Treiber, keine BitLocker-Schlüssel und keine Zugangsdaten enthalten.

Der Ordner sichert den Stand **vor** dem Entfernen der Esc-Zeitfenster
(Quellcommit `686b265`, Branch `backup/pre-no-timeout`). Auf der dedizierten
ESP liegt aktuell der Nachfolger ohne Timeout (`238dc07`). Die ESP heißt seit
dem 30.12.2026 `Z:` (Label `UNLOCK`, zuvor `F:`). Die Dateien hier werden vom
Tool nicht automatisch geladen.

Hinweis: Dieses Archiv entstand, als die ESP noch `F:` hieß. Die historischen
BCD-Sicherungen und älteren Sicherungsdateien können deshalb noch `F:` nennen.
Für den aktuellen Stand und alle Wiederherstellungsschritte gilt `Z:`.

## Inhalt

- `HeadlessBackups/pre-no-timeout-20261230-172550/`
  - alter Wrapper `HEADLESS.EFI` (40.960 Bytes)
  - alter Child `UNLOCK-HEADLESS.EFI` (68.608 Bytes)
  - `headless-state.json` – State passend zu diesem alten Paket
  - `package-manifest.json`, `firmware-before.txt`, `BACKUP-INFO.txt`
- `HeadlessBackups/20261230-163734603/` – BCD-Sicherung der erfolgreichen
  Testregistrierung (BCD-Export, Firmware-Stand vor/nach der Registrierung).
- `HeadlessBackups/20261230-163627405/` – BCD-Sicherung vor dem ersten,
  fehlgeschlagenen Registrierungsversuch. Historisch; für einen Rollback nicht
  erforderlich.
- `SHA256SUMS.txt` – SHA-256 aller Dateien in diesem Ordner.

Der alte Wrapper hat SHA-256
`448C0D8BEE603B923F43C67AAB4442CE11438E9B6939A5D55196F747A931F001`,
der alte Child
`8ECF922A9F609F5463DA8084A95E692C73D67CB987641B1803092012EF7C40DB`.

## Rollback

Der erste Rettungsweg braucht diese Dateien nicht: ausschalten, einschalten,
Firmware-Bootmenü öffnen (auf diesem Gigabyte-Board üblicherweise **F12**) und
**Windows Boot Manager** wählen. Der Eintrag `GPU Headless UNLOCK` bleibt
unabhängig davon erhalten.

Nur wenn du wieder das alte Verhalten mit den Esc-Fenstern willst:

1. Die aktuellen Dateien auf `Z:\EFI\WindowsGPUUnlock\` und den aktuellen State
   zuerst an einen anderen Ort kopieren.
2. Aus `HeadlessBackups\pre-no-timeout-20261230-172550\` die beiden alten
   EFI-Dateien nach `Z:\EFI\WindowsGPUUnlock\` kopieren:
   `HEADLESS.EFI` und `UNLOCK-HEADLESS.EFI`.
3. `headless-state.json` nach `internal-boot\install\headless-state.json`
   kopieren. State und EFI-Paar müssen zusammenpassen.
4. Die kopierten Dateien gegen `SHA256SUMS.txt` prüfen.
5. Keinesfalls `Headless.ps1 -EnableAutomatic` ausführen, nur um das alte Paket
   zurückzuholen.

Alternativ den Quellstand über den Branch `backup/pre-no-timeout` (Commit
`686b265`) wiederherstellen und das Paket mit der dokumentierten Toolchain neu
bauen.

## English summary

This is an owner-specific rollback archive for one Gigabyte Z590 UD AC
(BIOS F11b) / RTX 3080 10 GB LHR machine. It preserves the EFI pair, matching
state and BCD/package backups from before the Esc-timeout removal (source
commit `686b265`, branch `backup/pre-no-timeout`). The active package on the
dedicated ESP is the no-timeout build from commit `238dc07`; since 2026-12-30
that ESP is `Z:` (label `UNLOCK`, formerly `F:`). Files here are never loaded
automatically.

Note: this archive was created while the ESP was still called `F:`. Historical
BCD backups and older backup files may therefore contain `F:` paths. Current
paths and all restore steps use `Z:`.

**Do not use these files on another computer.** They contain machine-specific
partition and boot identifiers. The repository is public and this archive is
published at the owner's explicit request. It contains no NVIDIA firmware
assets, Windows drivers, BitLocker recovery keys or credentials.

For ordinary recovery from a failed test, use the firmware boot menu and choose
**Windows Boot Manager**; no file from this folder is needed. All files are
listed in `SHA256SUMS.txt`.
