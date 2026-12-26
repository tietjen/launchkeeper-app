# Quarantäne und Rückwege

LaunchKeeper löscht fast nie. Was beim Aufräumen wegkommt — ein Paket, die Reste einer gelöschten
App, ein Dienst, den du loswerden willst —, wird **verschoben**, nicht gelöscht: in die
**Quarantäne**. Von dort lässt es sich zurückholen. Dieses Kapitel erklärt, wo die Quarantäne
liegt, wie du etwas wiederherstellst und welche anderen Rückwege es gibt.

## Was die Quarantäne ist

Jede Aktion, die etwas wegnimmt, legt in der Quarantäne einen **Eintrag** an: einen Ordner mit

- `manifest.json` — was verschoben wurde, von wo, wann und mit welchem Ergebnis; geschrieben,
  bevor die erste Datei sich bewegt,
- `files/` — die Dateien selbst, unter ihrem **ursprünglichen Pfad**: aus
  `/Library/LaunchDaemons/com.example.plist` wird `files/Library/LaunchDaemons/com.example.plist`,
- bei Paketen `receipt/` — eine Kopie des Paketbelegs, falls er vergessen wurde.

Verschieben heißt in der Regel umbenennen auf demselben Laufwerk: Dann geht es sofort, braucht
keinen zusätzlichen Platz, und Besitzer und Rechte bleiben, wie sie waren. Liegt eine Datei auf
einem anderen Laufwerk als die Quarantäne, kopiert `mv` sie hinüber und entfernt danach das
Original.

## Zwei Ablagen

Es gibt zwei Quarantänen, je nachdem, wer etwas weggenommen hat:

| Ablage | Ort | Wer schreibt dort |
|---|---|---|
| **deine** | `~/Library/Application Support/launchkeeper/quarantine` | die App bei Aktionen ohne Administratorrechte (etwa App-Reste in `~/Library`) und die Kommandozeile `launchkeeper` |
| **die des Systems** | `/Library/Application Support/launchkeeper/quarantine` | **nur root** — das Hilfsprogramm bei allem, was Administratorrechte braucht (Paket-Deinstallationen, Dienste in `/Library`), und die Kommandozeile über `sudo` (`quarantine restore/purge --apply`) |

Neben der Quarantäne des Systems liegen dort zwei weitere Ordner des Hilfsprogramms:

```
/Library/Application Support/launchkeeper/
├── quarantine/         was das Hilfsprogramm weggenommen hat
├── backups/            Sicherungen der Startordner vor dem Entfernen
└── config-snapshots/   Kopien von Konfigurationsdateien vor einer Änderung
```

Dieser Baum gehört root, und niemand sonst darf hineinschreiben. Das ist Absicht: Würde das
Hilfsprogramm mit Administratorrechten in deinem Benutzerordner arbeiten, könnte jedes Programm,
das unter deinem Namen läuft, zwischen Prüfen und Schreiben einen Ordner umbenennen oder einen
Verweis unterschieben — und so das Hilfsprogramm dazu bringen, Systemdateien zu überschreiben.
Mehr dazu in [Kapitel 9](09-sicherheit-und-datenschutz.md#ein-baum-nur-root-schreibt).

Die App und die Kommandozeile **sehen beide Ablagen**; die Ansicht **Quarantäne** zeigt alle
Einträge zusammen, die neuesten oben.

## Die Ansicht Quarantäne

In der Seitenleiste unter **Ansichten › Quarantäne**. Seit 1.2.1 ist sie eine Liste mit Auswahl
wie die anderen Ansichten: Ein Klick auf eine Zeile zeigt rechts in der Detailspalte alles zu
diesem Eintrag; aufklappen musst du nichts mehr.

Jede Zeile zeigt

- ein **Häkchen** — bei jedem Eintrag, der noch Dateien hält (nicht bei leeren und
  wiederhergestellten). Seit 1.12.1 auch bei Einträgen, die nur im Terminal zurückgehen: Die App
  kann sie löschen, nur nicht wiederherstellen — **Aus der Quarantäne wiederherstellen** lässt
  sie deshalb aus,
- den **Titel**: das Paket, die Bundle-ID der App oder den Eintrag (seit 1.2.2 mit der Art in
  Worten, etwa „Hilfsprogramm com.example.tool“ statt `helper:com.example.tool`), darunter klein die **Art**:
  „App-Reste“, „Paket deinstalliert“ oder „Eintrag entfernt“,
- rechts den **Zustand**, die **Größe** (seit 1.5) und das **Datum**.

### Die Größe

Seit 1.5 zeigt die Ansicht, was jeder Eintrag auf der Festplatte belegt:

- in jeder Zeile zwischen Zustand und Datum, etwa „4 MB“. Solange gemessen wird, steht dort „…“;
  leere und wiederhergestellte Einträge zeigen keine Größe;
- in der Einleitung über der Liste die Summe: „N Einträge belegen“ (oder „1 Eintrag belegt“) und
  der Platz;
- in der Detailspalte in der Zeile **Größe**.

Gemeint ist der Platz, der auf der Festplatte für den **ganzen Ordner** des Eintrags belegt ist —
verschobene Dateien, Kopien von Paketbelegen und das Manifest. Das ist das, was **Endgültig
löschen** höchstens freigibt: Dateien, die sich Blöcke teilen, zählen voll.

**„mind. 3 MB“** ist eine Untergrenze: Ein Teil des Eintrags ließ sich nicht lesen. Das kommt nur
in der Quarantäne des Systems vor, denn eine Datei behält in der Quarantäne Besitzer und Rechte —
was vorher nur root lesen durfte, darf auch dort nur root lesen. Für diese Einträge fragt die App
das Hilfsprogramm nach der genauen Größe ([Kapitel 4](04-das-hilfsprogramm.md#die-größe-der-quarantäne-messen-ohne-touch-id)).
Ist es nicht eingerichtet oder veraltet, bleibt es bei der Untergrenze.

Gemessen wird im Hintergrund: jedes Mal, wenn sich die Liste ändert, wenn sich der Zustand eines
Eintrags ändert (etwa nach dem Wiederherstellen), nach einem Lauf der Warteschlange und bei
**Neu laden**. Verweisen folgt die Messung nie. Das Hilfsprogramm nimmt sich für eine Messung
seiner Quarantäne höchstens 30 Sekunden; was es in dieser Zeit nicht erreicht, bleibt bei
„mind.“. Ist seine Antwort selbst nur eine Untergrenze, ersetzt sie die Zählung der App nicht.

### Gruppiert nach dem, was wirklich dort liegt

Die Abschnitte richten sich danach, was ein Eintrag **jetzt** enthält — LaunchKeeper sieht dafür
auf der Festplatte nach, ob jeder verschobene Pfad in der Quarantäne liegt, und verlässt sich
nicht auf den Stand im `manifest.json` (dort steht etwa `applied-fail(5)` sowohl für einen
Eintrag, der nichts enthält, als auch für einen, dem nur ein Pfad fehlt):

| Abschnitt | Zustand in der Zeile | Bedeutung |
|---|---|---|
| **Fällig — älter als N Tage (Größe)** (seit 1.5) | wie sonst: „in der Quarantäne“ oder „N von M Pfaden“ | älter als die eingestellte Frist und noch mit Dateien — zum Löschen **vorgeschlagen**, siehe [unten](#fällig--ein-vorschlag-mehr-nicht) |
| **In der Quarantäne** | „in der Quarantäne“ (grün) | alle Pfade liegen dort und lassen sich wiederherstellen |
| **Unvollständig — nur ein Teil kam an** | „N von M Pfaden“ (orange) | ein Teil kam an, der Rest blieb an seinem Ort — meist, weil macOS das Verschieben verweigert hat ([Festplattenvollzugriff](05-eintraege-aendern.md#app-reste-und-der-festplattenvollzugriff)) |
| **Leer — nichts verschoben** | „leer“ | Versuche, bei denen macOS schon den ersten Schritt verweigert hat; sie enthalten keine Dateien |
| **Wiederhergestellt** | „wiederhergestellt“ | die Dateien sind zurück; der Eintrag ist nur noch das Protokoll davon |

Leere Abschnitte fehlen. Innerhalb eines Abschnitts stehen die neuesten Einträge oben.

### Fällig — ein Vorschlag, mehr nicht

Seit 1.5 steht ein Eintrag, der älter ist als eine Frist und noch Dateien enthält, in einem
eigenen Abschnitt ganz oben: **Fällig — älter als N Tage (Größe)** — in Klammern, was diese
Einträge zusammen belegen. Ein fälliger Eintrag steht nur dort, in keinem anderen Abschnitt.
Unter dem Abschnitt steht: „Ein Vorschlag, mehr nicht: LaunchKeeper löscht nichts von selbst. …“
— und, wenn fällige Einträge dabei sind, die nur root löschen darf, wie viele es sind
([unten](#was-nicht-dabei-ist)).

> **Wegen seines Alters wird nie etwas von selbst gelöscht.** „Fällig“ heißt nur: LaunchKeeper
> schlägt dir vor, den Eintrag zu löschen. Ob und wann, entscheidest du.

Nicht fällig werden

- Einträge, die noch als laufender Vorgang markiert sind (Stand `planned` im Manifest),
- wiederhergestellte Einträge,
- leere Einträge — für die gibt es **Leere Einträge entfernen**,
- Einträge, deren Datum sich nicht lesen lässt.

Die Frist stellst du in den Einstellungen (**⌘,**) im Abschnitt **Quarantäne** ein, mit dem
Auswahlfeld **Zum Löschen vorschlagen**: „nach 30 Tagen“, „nach 60 Tagen“, „nach 90 Tagen“
(Standard), „nach 180 Tagen“, „nach 365 Tagen“ oder „nie“. „nie“ schaltet den Vorschlag ab —
dann gibt es weder den Abschnitt noch den Knopf **Fällige löschen…**. Die Einstellung teilt sich
die App mit der Kommandozeile (`launchkeeper quarantine list --suggest-after-days N`, 0 = nie,
siehe [Kapitel 10](10-kommandozeile.md#die-quarantäne)); sie steht in
`~/Library/Application Support/launchkeeper/quarantine-settings.json`.

Wie du fällige Einträge löschst, steht
[unten](#fällige-einträge-in-einem-zug-löschen).

### Die Detailspalte

Zum gewählten Eintrag stehen rechts:

- der Titel, **Art**, **Zustand**, **Angelegt** (Datum und Uhrzeit, seit 1.5 mit dem Alter:
  „· 104 Tage alt“), **Größe** (seit 1.5, siehe [oben](#die-größe)) und **Ablage** — „deine
  Quarantäne“ oder „Quarantäne des Systems (Hilfsprogramm)“, siehe [oben](#zwei-ablagen) —,
  darunter ein Satz, was der Zustand bedeutet;
- bei einem fälligen Eintrag (seit 1.5) in Orange: „Älter als N Tage — zum Löschen vorgeschlagen.
  Von selbst wird nichts gelöscht.“;
- **Pfade**: jeder ursprüngliche Pfad, davor ein Symbol, ob er in der Quarantäne liegt oder nicht;
  bei Paketen zusätzlich „Paketbeleg vergessen — Kopie liegt in der Quarantäne“;
- **Begründung**: die Belege, die zur Aktion geführt haben — bei App-Resten etwa, warum die App
  als gelöscht gilt;
- die Knöpfe:
  - **Wiederherstellen…** öffnet das Blatt mit dem Plan — wie bei jeder Aktion
    ([Kapitel 5](05-eintraege-aendern.md)). Erst ein zweiter Klick führt aus. Bei leeren und
    wiederhergestellten Einträgen fehlt der Knopf; bei Einträgen, die nur im Terminal zurückgehen,
    steht an seiner Stelle der Befehl mit **Befehl kopieren** ([unten](#wer-was-wiederherstellt)).
  - **Im Finder zeigen** öffnet den Ordner des Eintrags.
  - **Endgültig löschen…** (seit 1.2) löscht den Eintrag ohne Rückweg — erst nach dem Plan,
    siehe [unten](#endgültig-löschen).

### Aktionsleiste und Rechtsklick

Seit 1.13 stehen die Aktionen der Ansicht **direkt über der Liste** statt in der Symbolleiste des
Fensters; dort bleibt nur **Neu laden**.

Sind Häkchen gesetzt, kommt eine zweite Zeile dazu: „N markiert“, **Wiederherstellen (n)**,
**Endgültig löschen (n)** und **Markierung aufheben**. n zählt, zu wie vielen der markierten
Einträge die Aktion passt — Wiederherstellen lässt aus, was nur im Terminal zurückgeht, und
Updates; Endgültig löschen lässt aus, was nur root löschen darf. Beide Knöpfe legen die Einträge
in die **Warteschlange**; ausgeführt wird erst dort, und vor dem Löschen fragt sie noch einmal
nach. Die Häkchen der eingereihten Einträge gehen weg, die der übrigen bleiben für die nächste
Aktion stehen. Danach steht in der Leiste „N zur Warteschlange hinzugefügt“ mit **Warteschlange
öffnen**. In der Warteschlange lässt sich die Aktion eines Quarantäne-Eintrags seit 1.13 nicht
mehr umstellen — nimm ihn heraus und reihe ihn neu ein.
Die rechte Spalte bietet dasselbe wie bisher unter **Zur Warteschlange hinzufügen**.

Ein **Rechtsklick** auf eine Zeile öffnet dieselben Aktionen an der Maus:

- **Ankreuzen** oder **Häkchen entfernen**,
- **Wiederherstellen — in die Warteschlange** und **Endgültig löschen — in die Warteschlange**.
  Auf einer **angekreuzten** Zeile gelten sie für alle markierten Einträge (wie im Finder), das
  Menü nennt die Anzahl; auf jeder anderen Zeile nur für diesen Eintrag,
- **Aus der Warteschlange nehmen**, wenn der Eintrag dort schon steht,
- **Im Finder zeigen** und **Alle ankreuzen (N)**.

Was zu einem Eintrag nicht passt, ist ausgegraut. Die Knöpfe der ersten Zeile:

- **Alle ankreuzen (N)** (seit 1.6, ⇧⌘A) setzt das Häkchen bei allen Einträgen, die eines haben
  und noch nicht in der Warteschlange stehen; N zählt, wie viele das noch sind. Ausgeführt wird
  dabei nichts ([Kapitel 6](06-die-warteschlange.md#alle-ankreuzen)).
- **Fällige löschen… (N)** (seit 1.5) erscheint nur, wenn etwas fällig ist; N ist die Zahl der
  fälligen Einträge, die sich so löschen lassen — die, die nur root löschen darf, zählen nicht
  mit. Solange die Warteschlange läuft, ist der Knopf gesperrt. Er fragt erst nach
  und löscht dann alle fälligen Einträge endgültig — siehe
  [Fällige Einträge in einem Zug löschen](#fällige-einträge-in-einem-zug-löschen).
- **Leere Einträge entfernen (N)** (seit 1.2.1) erscheint nur, wenn **deine** Quarantäne leere
  Einträge hat. Nach einer Rückfrage („N leere Einträge entfernen?“) löscht es genau die Einträge,
  in denen keine Datei liegt — gescheiterte Versuche —, unter deinem Namen, ohne Touch ID.
  Einträge mit Dateien bleiben; es geht nichts verloren, was sich wiederherstellen ließe. Danach
  steht unter der Einleitung „N leere Einträge entfernt.“ Leere Einträge der Ablage **des
  Systems** räumt der Knopf nicht mit weg — sie bleiben eine Entscheidung je Eintrag mit
  **Endgültig löschen…** und Touch ID.
- **Neu laden** liest die Quarantäne erneut und misst die Größen neu, etwa nachdem du im
  Terminal etwas geändert hast.

Seit LaunchKeeperKit 0.13.1 entstehen keine neuen leeren Einträge mehr: Verschiebt ein Lauf
nichts, behält der Kern auch keinen Eintrag. Vorher legte jeder erneute Versuch einen leeren
Eintrag mit dem Stand `applied-fail` an; diese alten räumt **Leere Einträge entfernen** weg.

Mehrere Einträge auf einmal: Häkchen setzen — einzeln oder mit **Alle ankreuzen** —, rechts
**Aus der Quarantäne wiederherstellen** oder, seit 1.6, **Endgültig löschen** wählen, dann in
der [Warteschlange](06-die-warteschlange.md) ausführen — Einträge des Systems mit einer einzigen
Touch-ID-Abfrage. Zum Löschen siehe
[unten](#mehrere-einträge-über-die-warteschlange-löschen).

### Wer was wiederherstellt

| Eintrag | Wiederherstellen |
|---|---|
| in **deiner** Ablage, alle Pfade in deinem Benutzerordner | die App selbst, ohne Administratorrechte |
| in der Ablage **des Systems** | das Hilfsprogramm, nach Touch ID oder Passwort |
| in **deiner** Ablage, aber mit Pfaden außerhalb deines Benutzerordners | **nur im Terminal** |

Die letzte Zeile betrifft Einträge von der Kommandozeile und aus Versionen vor Kit 0.12 — etwa
ein Paket, das du im Terminal deinstalliert hast, oder ein entferntes Hilfsprogramm aus
`/Library/PrivilegedHelperTools`. Sie liegen in deiner Ablage, das Zurücklegen braucht aber
Administratorrechte. Das Hilfsprogramm stellt nur Einträge wieder her, die es selbst angelegt
hat. Das Kästchen solcher Einträge (seit 1.12.1) gilt nur für **Endgültig löschen**. Statt
**Wiederherstellen…** steht in der Detailspalte (seit 1.2.2 mit einem Satz, warum)
„Wiederherstellen nur im Terminal:“, darunter der Befehl mit `--apply` und der Knopf
**Befehl kopieren**. Ohne `--apply` zeigt die Kommandozeile erst den Plan:

```bash
launchkeeper quarantine restore 2026-09-27-101500Z-uninstall-com.example.tool    # erst der Plan
launchkeeper quarantine restore 2026-09-27-101500Z-uninstall-com.example.tool --apply
```

Für die Schritte, die root brauchen, fragt `launchkeeper` per `sudo` nach deinem Passwort.

### Was das Hilfsprogramm ablehnt

Auch bei Einträgen seiner eigenen Ablage prüft das Hilfsprogramm unmittelbar vor dem
Zurücklegen, ob es dem Eintrag trauen kann. Es lehnt ab, wenn

- ein ursprünglicher Pfad **in deinem Benutzerordner** liegt — root schreibt dort nicht,
- ein ursprünglicher Pfad **dort liegt, wo Benutzer schreiben können**: `/Users/`, die
  temporären Ordner, `/Volumes/`, `/opt/homebrew/` oder unter einem Ordner, den ein Benutzer
  ohne Administratorrechte ändern kann,
- ein Pfad unter `/System` liegt oder kein sauberer absoluter Pfad ist,
- im Eintrag etwas nicht root gehört, ein Verweis (Symlink) steckt oder ein Pfad nicht zu seinem
  Ursprung passt.

In den ersten beiden Fällen nennt die Begründung den Weg, der noch geht: `launchkeeper quarantine
restore <Name>` im Terminal.

> **Wiederherstellen überschreibt nie.** Liegt am ursprünglichen Ort inzwischen etwas Neues, wird
> dieser Pfad übersprungen und im Ergebnis genannt.

## Endgültig löschen

Einen Eintrag der Quarantäne endgültig zu löschen ist die einzige echte Löschung in LaunchKeeper.
Danach gibt es keinen Rückweg mehr. Deshalb geschieht es nur ausdrücklich — in der App oder im
Terminal. In der App gibt es drei Wege:

- am einzelnen Eintrag mit **Endgültig löschen…** ([unten](#in-der-app)),
- für alle [fälligen](#fällig--ein-vorschlag-mehr-nicht) Einträge nach einer Rückfrage
  [in einem Zug](#fällige-einträge-in-einem-zug-löschen) (seit 1.5),
- für angekreuzte Einträge [über die Warteschlange](#mehrere-einträge-über-die-warteschlange-löschen)
  (seit 1.6), die vor dem Lauf noch einmal nachfragt.

### In der App

Seit 1.2 gibt es in der Ansicht **Quarantäne** **Endgültig löschen…** — seit 1.2.1 in der
Detailspalte des gewählten Eintrags. Der Knopf öffnet das gewohnte Blatt:

- **Erst der Plan.** Ein einziger Schritt, `rm -rf -- <Ordner des Eintrags>` — „delete the
  quarantine entry for good — NOT restorable“ (Meldungen des Kerns bleiben englisch); dazu der
  Hinweis des Kerns, wie viele Pfade gelöscht würden, und eine Warnung, wenn der Eintrag nicht
  vollständig angelegt wurde.
- **Ein roter Hinweis** über den Knöpfen: „Nicht wiederherstellbar: Die Dateien dieses Eintrags
  werden gelöscht, nicht in den Papierkorb gelegt. Es gibt danach keinen Rückweg.“
- **Endgültig löschen** führt aus — „Endgültig löschen (Touch ID)“, wenn es über das
  Hilfsprogramm geht. Die Eingabetaste löst diesen Knopf nicht aus; es braucht einen bewussten
  Klick.

Auch wiederhergestellte Einträge lassen sich so löschen; dann verschwindet, was von ihnen noch
übrig ist. Mehrere Einträge auf einmal gehen seit 1.6 über Häkchen und die Warteschlange
([unten](#mehrere-einträge-über-die-warteschlange-löschen)); bis 1.5 gab es dafür weder Häkchen
noch einen Platz in der Warteschlange.

### Wer was löscht

| Eintrag | Endgültig löschen |
|---|---|
| in der Ablage **des Systems** | das Hilfsprogramm, nach Touch ID oder Passwort — jedes Mal (bei **Fällige löschen…** und in der Warteschlange einmal für alle) |
| in **deiner** Ablage, durch und durch deiner | die App selbst, ohne Administratorrechte und ohne Touch ID |
| in **deiner** Ablage, mit Dateien, die nur root löschen darf | **nur im Terminal** |

- **Ablage des Systems:** Alles, was die App mit Administratorrechten getan hat. Bevor das
  Hilfsprogramm löscht, prüft es, dass der Eintrag einer seiner eigenen ist — er gehört root und
  war für niemand sonst schreibbar.
- **Durch und durch deiner** heißt: Jeder Ordner im Eintrag gehört dir und ist für dich
  schreibbar, und keine Datei ist gesperrt oder unveränderbar. Das ist der typische Fall bei
  App-Resten.
- **Mit Dateien, die nur root löschen darf** — etwa ein Paket, das du mit der Kommandozeile über
  `sudo` deinstalliert hast: Das Blatt zeigt den Plan, kann ihn aber nicht ausführen. Unter
  „Braucht Administratorrechte“ erklärt es, dass das Hilfsprogramm nur Einträge löscht, die es
  selbst angelegt hat, und nennt den Befehl `launchkeeper quarantine purge <Name> --apply` mit
  **Kopieren**; im Terminal fragt macOS nach deinem Passwort (gesperrte Dateien vorher mit
  `chflags -R nouchg` entsperren). Es ist dieselbe Regel wie beim
  [Wiederherstellen](#wer-was-wiederherstellt) solcher Einträge.

### Fällige Einträge in einem Zug löschen

Seit 1.5 steht in der Symbolleiste **Fällige löschen… (N)**, sobald etwas
[fällig](#fällig--ein-vorschlag-mehr-nicht) ist. Der Knopf löscht nicht sofort, er fragt:

- **„N fällige Einträge endgültig löschen?“** (bei einem einzigen „1 fälligen Eintrag endgültig
  löschen?“), darunter, was zutrifft:
  - „Das gibt bis zu X frei.“ — fehlt, solange die Größen noch nicht gemessen sind;
  - „Die Dateien sind danach weg — ohne Rückweg.“;
  - „Für die Quarantäne des Systems (N) fragt macOS einmal nach Touch ID oder Passwort.“;
  - „Nicht dabei (N): Einträge in der Quarantäne des Systems — das Hilfsprogramm ist nicht
    eingerichtet oder nicht aktuell.“;
  - „Nicht dabei (N): Einträge, die nur root löschen darf — die gehen einzeln im Terminal.“
- Erst **Endgültig löschen** führt aus.

**„Bis zu“**, weil die Größe der belegte Platz ist: Teilen sich Dateien Blöcke, wird weniger
frei, als dort steht.

**Die Rückfrage gilt für genau die Einträge, die beim Klick auf den Knopf fällig waren.** Ändert
sich die Liste, die Frist oder das Datum, während sie offen ist, wird nichts gelöscht, was nicht
dazugehörte. Was beim Bestätigen nicht mehr fällig oder nicht mehr da ist, wird übersprungen —
die Menge kann nur kleiner werden.

Danach geschieht für jeden Eintrag dasselbe wie bei **Endgültig löschen…** am einzelnen Eintrag —
mit denselben Prüfungen, einer Zeile im Protokoll und einem Eintrag im
[Verlauf](03-die-ansichten.md#verlauf) je Eintrag:

| Eintrag | Wer löscht |
|---|---|
| in **deiner** Ablage, durch und durch deiner | die App selbst, einen nach dem anderen, ohne Touch ID |
| in der Ablage **des Systems** | das Hilfsprogramm, alle als **ein** Stapel — eine einzige Abfrage nach Touch ID oder Passwort mit dem Text „LaunchKeeper möchte N Einträge der Quarantäne endgültig löschen.“ |
| in **deiner** Ablage, mit Dateien, die nur root löschen darf | **nicht dabei** — einzeln im Terminal |

#### Was nicht dabei ist

- **Einträge deiner Ablage, die nur root löschen darf.** Sie stehen weiter unter **Fällig**,
  gehören aber nicht zum gesammelten Löschen und zählen nicht in der Zahl am Knopf. Unter dem
  Abschnitt steht dann: „N davon darf nur root löschen: Diese gehen einzeln im Terminal —
  „Endgültig löschen…“ in der Detailspalte nennt den Befehl.“ Das weiß LaunchKeeper erst, wenn
  die Größen gemessen sind. Der Weg ist der von [oben](#wer-was-löscht).
- **Einträge des Systems ohne brauchbares Hilfsprogramm.** Ist das Hilfsprogramm nicht
  eingerichtet oder nach einem Update veraltet und noch nicht neu gestartet
  ([Kapitel 4](04-das-hilfsprogramm.md#versionen-und-updates)), versucht LaunchKeeper diese
  Einträge gar nicht erst; die Rückfrage sagt es („Nicht dabei …“). Sind **nur** Einträge des
  Systems fällig, öffnet sich keine Rückfrage; unter der Einleitung steht dann: „Die fälligen
  Einträge liegen in der Quarantäne des Systems. Dafür muss das Hilfsprogramm eingerichtet und
  aktuell sein (Einstellungen › Hilfsprogramm).“

#### Das Ergebnis

Unter der Einleitung steht danach, was geschehen ist:

- „N Einträge endgültig gelöscht. Bis zu X frei.“ (oder „1 Eintrag endgültig gelöscht. …“) —
  alles ging;
- „N von M Einträgen endgültig gelöscht.“ — ein Teil blieb. Darunter steht **jeder** Eintrag, der
  geblieben ist, mit der Begründung des Kerns. Ist eine Löschung mittendrin stehen geblieben,
  steht dort auch der Hinweis des Kerns, wo der Rest liegt — dieser Rest steht nicht mehr in der
  Ansicht;
- „N waren inzwischen nicht mehr fällig oder nicht mehr da und sind geblieben.“ — ein Teil wurde
  übersprungen; war es alles: „Nichts gelöscht — die Einträge sind inzwischen nicht mehr fällig
  oder nicht mehr da.“;
- „Die Anmeldung wurde abgebrochen — die Einträge des Systems sind geblieben.“ — du hast die
  Abfrage von macOS abgebrochen.

Die Kommandozeile löscht nicht gesammelt: `launchkeeper quarantine list --due` zeigt die fälligen
Einträge, gelöscht wird dort einer nach dem anderen.

### Mehrere Einträge über die Warteschlange löschen

Seit 1.6 lassen sich angekreuzte Einträge gesammelt löschen — nicht nur die fälligen:

1. **Häkchen setzen**, einzeln oder mit **Alle ankreuzen (N)** (⇧⌘A) in der Aktionsleiste über der Liste. Ein
   Häkchen haben dieselben Einträge wie bisher: nicht die leeren, nicht die wiederhergestellten
   und nicht die, die nur im Terminal zurückgehen.
2. In der rechten Spalte unter **Zur Warteschlange hinzufügen** **Endgültig löschen** wählen —
   der Knopf steht dort neben **Aus der Quarantäne wiederherstellen**. Der Zähler („n von m“)
   zeigt, wie viele der angekreuzten Einträge dabei sind: Einträge, die nur das Terminal löschen
   kann, bleiben draußen ([oben](#wer-was-löscht)). Gezählt wird nur, was noch ein Häkchen haben
   kann — ein Eintrag, der inzwischen wiederhergestellt wurde, fällt heraus. Darunter steht: „Endgültig löschen hat keinen
   Rückweg. Die Warteschlange fragt vor dem Ausführen noch einmal nach.“
3. In der [Warteschlange](06-die-warteschlange.md) **Plan prüfen** und **Alle ausführen**. Vor
   einem Lauf, der solche Aufträge enthält, fragt sie noch einmal — „Mehrere Aufträge löschen
   endgültig“ oder „1 Auftrag löscht endgültig“ — und nennt die Einträge beim Namen (bis zu
   acht, danach „und N weitere“). Erst **Alle ausführen** in dieser Rückfrage startet. Die
   Eingabetaste auf **Alle ausführen** löscht deshalb nie ungefragt, und gelöscht wird genau
   das, was du bestätigt hast: Ein nicht bestätigter Auftrag wird abgelehnt („nicht bestätigt —
   endgültiges Löschen läuft nur nach deiner Bestätigung“)
   ([Kapitel 6](06-die-warteschlange.md#rückfrage-vor-endgültigem-löschen)).

Wer löscht, ist dasselbe wie am einzelnen Eintrag: Einträge der Ablage des Systems löscht das
Hilfsprogramm — mit **einer** Touch-ID-Abfrage für den ganzen Lauf, wie in der Warteschlange
üblich —, deine eigenen die App selbst. Je Eintrag ist es dieselbe geprüfte Löschung wie bei
**Endgültig löschen…**.

**Und „Fällige löschen…“?** Das bleibt, wie es ist: Es löscht nur die fälligen Einträge, direkt
aus der Ansicht, nach seiner eigenen Rückfrage. Über Häkchen und Warteschlange wählst du selbst,
welche Einträge gehen — gleich, wie alt sie sind —, und erledigst das Löschen zusammen mit
anderen Aufträgen in einem Lauf.

### Im Terminal

```bash
launchkeeper quarantine list                     # was liegt dort, mit Namen, Größe und Alter
launchkeeper quarantine list --due               # nur die fälligen Einträge (seit Kit 0.16)
launchkeeper quarantine purge <Name>             # nur der Plan, nichts wird gelöscht
launchkeeper quarantine purge <Name> --apply     # endgültig löschen — NICHT wiederherstellbar
```

- **Ohne `--apply` passiert nichts.** Der Plan nennt, wie viele Pfade gelöscht würden, und warnt,
  wenn der Eintrag nicht vollständig angelegt wurde — dann erst `quarantine restore` prüfen.
- Gelöscht wird genau dieser eine Ordner; vorher prüft `launchkeeper`, dass er direkt in einer
  der beiden Quarantänen liegt. Einen Eintrag deiner Ablage, der durch und durch dir gehört,
  löscht es ohne `sudo` (seit LaunchKeeperKit 0.13); sonst mit `sudo rm -rf`, und das Terminal
  fragt nach deinem Passwort.
- Danach prüft `launchkeeper`, dass der Ordner wirklich weg ist.

## Andere Rückwege

Nicht alles geht über die Quarantäne. Jede Aktion nennt ihren Rückweg schon im Plan und im
Ergebnis (Zeile **Rückweg**).

### Deaktivieren ↔ Wieder aktivieren

**Deaktivieren** ändert nur einen Zustand, keine Datei. Der Rückweg ist **Wieder aktivieren** am
selben Eintrag — in der Detailspalte oder in der Warteschlange. Deaktivierte Einträge bleiben im
Inventar sichtbar.

### Sicherungen der Startordner

**Entfernen** einer verwaisten Startdatei ist die eine Aktion, die eine Datei löscht. Vorher
sichert LaunchKeeper die Startordner — ohne Sicherung keine Löschung:

| Wer | Wohin |
|---|---|
| App ohne Administratorrechte, Kommandozeile | `~/Library/Application Support/launchkeeper/backups` |
| Hilfsprogramm | `/Library/Application Support/launchkeeper/backups` |

Der Rückweg im Ergebnis nennt die Sicherung beim Namen. Zurückgelegt wird im Terminal; der
Befehl findet Sicherungen in beiden Orten:

```bash
launchkeeper restore <Sicherung>              # Plan
launchkeeper restore <Sicherung> --apply      # zurückkopieren
launchkeeper enable <Label> --now --apply     # und wieder laden
```

### Kopien von Konfigurationsdateien

Bevor LaunchKeeper eine Konfigurationsdatei ändert — deine crontab, die Einstellungen des
Anmeldefensters —, legt es eine Kopie ab: in deinem Benutzerordner unter
`~/Library/Application Support/launchkeeper/config-snapshots`, beim Hilfsprogramm unter
`/Library/Application Support/launchkeeper/config-snapshots`. Der Rückweg im Plan nennt den
Befehl, der den alten Stand aus dieser Kopie wiederherstellt.

### Rückwege in der Warteschlange

Nach einem Lauf der Warteschlange legt **Rückwege hinzufügen** für alles, was in dieser Sitzung
erledigt wurde, den Rückweg als neue Einträge an: **Deaktivieren** ↔ **Wieder aktivieren**, und
**Aus der Quarantäne wiederherstellen** für alles, was in die Quarantäne ging. Für gelöschte
verwaiste Startdateien gibt es dort keinen Eintrag — deren Rückweg ist die Sicherung oben. Was
über die Warteschlange endgültig gelöscht wurde (seit 1.6), hat keinen Rückweg.
Einzelheiten in [Kapitel 6](06-die-warteschlange.md#aufräumen-und-rückwege).

## Weiter

- [Kapitel 9 — Sicherheit und Datenschutz](09-sicherheit-und-datenschutz.md)
