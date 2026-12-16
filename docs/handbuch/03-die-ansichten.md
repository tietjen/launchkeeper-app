# Die Ansichten

Die Liste aller Einträge beantwortet die Frage „Was startet hier?“. Für andere Fragen hat
LaunchKeeper eigene **Ansichten** — in der Seitenleiste unter **Ansichten** und, ganz unten, die
**Warteschlange** und den **Verlauf**. Jede beginnt mit einem grauen Satz, der sagt, was sie zeigt und was du dort
tun kannst.

| Ansicht | Die Frage dahinter |
|---|---|
| **Hintergrund** | Welche App darf was im Hintergrund — und warum ist etwas aus? |
| **Pakete** | Was hat ein Installationsprogramm hinterlassen? |
| **App-Reste** | Was blieb von gelöschten Apps übrig? |
| **Quarantäne** | Was hat LaunchKeeper weggenommen, und wie kommt es zurück? |
| **Beobachtung** | Was ist neu dazugekommen oder hat sich geändert? |
| **Warteschlange** | Was soll in einem Rutsch erledigt werden? |
| **Verlauf** (seit 1.4) | Was hat LaunchKeeper wirklich ausgeführt — und wie ging es aus? |

## Hintergrund

Diese Ansicht baut nach, was macOS unter **Systemeinstellungen › Allgemein › Anmeldeobjekte &
Erweiterungen** zeigt — dieselbe Liste, mit dem, was dahintersteckt.

- **Beim Anmelden öffnen** — Apps, die du (oder sie selbst) als Anmeldeobjekt eingetragen hast.
- **Im Hintergrund erlauben — Apps und Entwickler** — eine Zeile je App oder Entwickler, wie in
  den Systemeinstellungen, mit dem Zustand des Schalters rechts:

  | Anzeige | Bedeutung |
  |---|---|
  | **an** (grün) | darf im Hintergrund laufen |
  | **aus** (grau) | in den Systemeinstellungen ausgeschaltet |
  | **gemischt** (orange) | ein Teil der Komponenten an, ein Teil aus |
  | **App** (blau) | die App selbst ist als Hintergrundobjekt registriert |
  | **–** (grau) | nichts registriert — weder Komponenten noch die App selbst |

- **Im Hintergrund erlauben — ohne Entwicklerangabe** — Einträge, für die macOS keinen
  Entwickler kennt, meist nicht signierte Werkzeuge oder Skripte. Die Systemeinstellungen nennen
  sie nach dem Programm, das sie startet; deshalb tauchen dort Namen wie „bash“ oder „arch“
  mehrfach auf. LaunchKeeper schreibt in die zweite Zeile, was tatsächlich dahintersteckt.

### Schalter oder launchd

Ein Eintrag kann auf zwei Wegen abgeschaltet sein, und die Systemeinstellungen zeigen nur einen
davon:

- **Der Schalter von macOS** — das, was du in den Systemeinstellungen umlegst. Ihn zeigt diese
  Ansicht als „an“ oder „aus“.
- **Eine launchd-Einstellung** — so schaltet LaunchKeeper (oder `launchctl disable`) einen
  Dienst ab. Die Systemeinstellungen sehen das nicht: Dort kann „an“ stehen, während der Dienst
  trotzdem nicht startet. LaunchKeeper markiert solche Zeilen mit einem **orangen Ausrufezeichen**
  („Mindestens eine Komponente ist per launchd deaktiviert — in der Systemeinstellung unsichtbar“).

### Die Detailspalte

Zu einer Zeile zeigt die rechte Spalte die Ampel, die Fakten (App- oder Entwickler-Eintrag, Team,
Anzahl der Komponenten) und darunter **Komponenten** — jede mit ihrem Zustand, „launchd: aus“ und
„läuft“, wo es zutrifft.

Unter den nächsten Schritten:

- **In den Systemeinstellungen umschalten** — **Öffnen** führt dich an die richtige Stelle.
  Diesen Schalter verwaltet macOS selbst; LaunchKeeper schreibt dort nicht hinein.
- **„…“ im Inventar zeigen** — springt zu der einzelnen Komponente in der Liste aller Einträge.
  Dort lässt sie sich einzeln steuern, etwa per launchd deaktivieren.

## Pakete

Installationspakete (`.pkg`) hinterlassen einen **Beleg**: eine Liste aller Dateien, die sie
installiert haben. Diese Ansicht zeigt jeden Beleg auf dem Mac mit **Paket** (der genauen
Paket-ID), **Version**, **Installiert** (Datum), **Dateien**, **Fehlen** und den **Einträgen** im
Inventar, die zu dem Paket gehören.

Fehlen Dateien, wurde das Programm meist schon gelöscht — etwa in den Papierkorb gezogen —, und
der Beleg ist liegen geblieben. Der Knopf **Nur mit fehlenden Dateien** in der Symbolleiste zeigt
nur solche Pakete.

Die Detailspalte urteilt nach den **eigenen** Dateien des Pakets. Geteilte Ordner wie
`/Applications`, die ein Beleg mitführt, zählen dabei nicht — sie gibt es immer.

| Befund | Bedeutung |
|---|---|
| „Installiertes Paket“ | alle eigenen Dateien sind da |
| „Teilweise noch installiert“ | ein Teil fehlt („… von … eigenen Dateien fehlen“) |
| „Installationsbeleg ohne Dateien …“ | das Programm ist weg, nur der Beleg blieb |

Darunter steht, was zu dem Paket **automatisch startet**, und einer von zwei Schritten:

- **Deinstallieren (Vorschau)** — solange noch Dateien da sind. Genommen wird nur, was noch
  **unverändert** vom Paket stammt; veränderte und mit anderen Paketen geteilte Dateien bleiben.
  Was genommen wird, wandert in die Quarantäne und lässt sich wiederherstellen. Erst wenn nichts
  Eigenes mehr übrig ist, wird auch der Beleg vergessen.
- **Beleg entfernen** — wenn alle Dateien längst fehlen. LaunchKeeper vergisst den Beleg und legt
  eine Kopie in die Quarantäne.

Beides braucht Administratorrechte und läuft über das Hilfsprogramm
([Kapitel 4](04-das-hilfsprogramm.md)). Der Plan zeigt vorher Datei für Datei, was sich bewegt und
was bleibt ([Kapitel 5](05-eintraege-aendern.md)).

> Ein App-Paket, das sich seit der Installation selbst aktualisiert hat, bleibt **ganz** stehen.
> Die unveränderte Hälfte herauszunehmen hinterließe eine kaputte App.

## App-Reste

Löscht man eine App, bleiben ihre Einstellungen, Caches und Daten in `~/Library` (und manchmal in
`/Library`) liegen. Diese Ansicht sucht sie.

Beim ersten Öffnen prüft LaunchKeeper, welche Apps **wirklich** weg sind — in den
Programme-Ordnern, bei LaunchServices und bei Spotlight („Prüfe, welche Apps wirklich weg sind —
LaunchServices, Spotlight, App-Ordner …“). Das dauert etwa eine halbe Minute.

Jede Zeile nennt die Bundle-ID, die Größe und das Urteil. Gezeigt wird zunächst nur, was
nachweislich zu einer gelöschten App gehört (Urteil `gone`, orange).

### Urteil und Begründung

In der Detailspalte steht das Urteil mit seiner Begründung:

| Überschrift | Urteil |
|---|---|
| „Reste einer gelöschten App“ | die App ist nicht mehr installiert — mit den Belegen dafür und dem, woran man erkennt, dass es eine App war |
| „Daten einer installierten App“ | die App ist noch da, mit dem Grund |
| „Nicht sicher zuzuordnen“ | das Urteil ist unsicher, etwa weil eine andere App desselben Herstellers noch installiert ist |
| „Daten eines Werkzeugs oder Frameworks“ | keine App gefunden — aber nichts zeigt, dass es je eine App war |

Die Hürde ist absichtlich hoch: Antwortet Spotlight nicht, heißt das „unsicher“, nie „weg“. Und
ohne Spuren einer echten App (Sandbox-Container, gespeicherter Fensterzustand, typische
Einstellungen grafischer Apps) gilt ein Ordner nicht als App-Rest.

**Auch vorhandene/unklare zeigen** in der Symbolleiste listet zusätzlich alles, was nicht
eindeutig weg ist — nützlich, wenn du wissen willst, warum etwas **nicht** angeboten wird.

**Neu prüfen** sucht die App-Reste noch einmal. Das Inventar liest es nicht neu ein; dafür ist
**Neu einlesen** (⌘R) da.

### In die Quarantäne verschieben

Bei einer gelöschten App steht unter den nächsten Schritten **In die Quarantäne verschieben**:
Einstellungen, Caches und App-Daten wandern in die Quarantäne und lassen sich zurückholen, falls
die App zurückkommt. Darunter steht jeder einzelne Pfad mit **… im Finder zeigen**.

> Liegen Reste auch in `/Library`, braucht das Verschieben Administratorrechte. Diese Aktion führt
> die App selbst nicht mit Administratorrechten aus; das Blatt nennt dann den Befehl für das
> Terminal ([Kapitel 5](05-eintraege-aendern.md)).

> **Daten in `~/Library/Containers` brauchen den Festplattenvollzugriff.** macOS schützt die Daten
> anderer Apps in ihren Behältern, auch wenn die App gelöscht ist. Ohne Festplattenvollzugriff für
> LaunchKeeper verweigert macOS das Verschieben; seit 1.3 zeigt der Plan das vorher an, und es wird
> nichts verschoben. Abhilfe:
> Systemeinstellungen › Datenschutz & Sicherheit › Festplattenvollzugriff → LaunchKeeper einschalten
> (oder mit **+** hinzufügen), LaunchKeeper neu starten, erneut versuchen. Einzelheiten in
> [Kapitel 5](05-eintraege-aendern.md#app-reste-und-der-festplattenvollzugriff).

## Quarantäne

Alles, was LaunchKeeper wegnimmt, landet hier — **verschoben, nicht gelöscht**. Seit 1.2.1 ist
die Ansicht eine Liste mit Auswahl wie die anderen: Jede Zeile ist ein **Eintrag** der Quarantäne
mit einem Häkchen (nur bei Einträgen, die sich in der App wiederherstellen lassen), dem Titel —
Paket, Bundle-ID der App oder Eintrag —, darunter der Art („App-Reste“, „Paket deinstalliert“,
„Eintrag entfernt“), rechts dem Zustand, der Größe (seit 1.5) und dem Datum.

Die **Größe** (seit 1.5) ist der Platz, den der Eintrag auf der Festplatte belegt, etwa „4 MB“ —
das, was **Endgültig löschen** höchstens freigibt. Solange gemessen wird, steht dort „…“; leere
und wiederhergestellte Einträge zeigen keine Größe. „mind. 3 MB“ heißt: Ein Teil des Eintrags
ließ sich nicht lesen. Das kommt nur in der Quarantäne des Systems vor und nur, solange das
Hilfsprogramm nicht aushilft. In der Einleitung über der Liste steht die Summe: „N Einträge
belegen“ und der Platz.

Die Abschnitte richten sich danach, was ein Eintrag **jetzt** enthält — LaunchKeeper sieht auf der
Festplatte nach, nicht im Stand des Manifests:

- **Fällig — älter als N Tage (Größe)** (seit 1.5) — Einträge, die älter sind als die
  eingestellte Frist und noch Dateien enthalten; sie stehen nur hier. Ein Vorschlag, mehr nicht:
  LaunchKeeper löscht nichts von selbst.
- **In der Quarantäne** — alle Pfade liegen dort.
- **Unvollständig — nur ein Teil kam an** — „N von M Pfaden“; der Rest blieb an seinem Ort.
- **Leer — nichts verschoben** — Versuche, bei denen macOS schon den ersten Schritt verweigert hat.
- **Wiederhergestellt** — die Dateien sind zurück.

Ein Klick auf eine Zeile zeigt rechts die Detailspalte: Titel, **Art**, **Zustand**, **Angelegt**
(seit 1.5 mit dem Alter, etwa „· 104 Tage alt“), **Größe** (seit 1.5),
**Ablage** („deine Quarantäne“ oder „Quarantäne des Systems (Hilfsprogramm)“), einen Satz, was der
Zustand bedeutet, bei fälligen Einträgen in Orange „Älter als N Tage — zum Löschen vorgeschlagen.
Von selbst wird nichts gelöscht.“, unter **Pfade** jeden ursprünglichen Pfad mit einem Symbol, ob er in der
Quarantäne liegt, gegebenenfalls „Paketbeleg vergessen — Kopie liegt in der Quarantäne“, unter
**Begründung** die Belege (bei App-Resten etwa, warum die App als gelöscht gilt), und die Knöpfe:

- **Wiederherstellen…** — öffnet das Blatt mit dem Plan, wie bei jeder Aktion
  ([Kapitel 5](05-eintraege-aendern.md)). Wiederherstellen überschreibt nie: Steht am alten Ort
  inzwischen etwas Neues, wird dieser Pfad übersprungen und genannt. Fehlt bei leeren und
  wiederhergestellten Einträgen.
- **Im Finder zeigen** — öffnet den Ordner des Eintrags.
- **Endgültig löschen…** (seit 1.2) — öffnet das Blatt mit dem Plan; danach gibt es
  keinen Rückweg. Mehr dazu unten.

In der Symbolleiste:

- **Fällige löschen… (N)** (seit 1.5) — nur, wenn etwas fällig ist. Nach einer Rückfrage, die
  nennt, wie viel Platz höchstens frei wird, löscht es die fälligen Einträge endgültig — ohne
  Rückweg. Mehr dazu unten.
- **Leere Einträge entfernen (N)** (seit 1.2.1) — nur, wenn **deine** Quarantäne leere Einträge
  hat. Nach einer Rückfrage löscht es die Einträge, in denen keine Datei liegt, unter deinem Namen
  und ohne Touch ID; danach steht dort „N leere Einträge entfernt.“ Leere Einträge der Quarantäne
  des Systems bleiben stehen — die löschst du einzeln.
- **Neu laden** — liest die Quarantäne neu und misst die Größen erneut, etwa nachdem du im
  Terminal etwas geändert hast.

Mehr in [Kapitel 8](08-quarantaene-und-rueckwege.md#die-ansicht-quarantäne).

### Zwei Quarantänen

App und Kommandozeile teilen sich die Quarantäne. Es gibt davon zwei:

| Ort | Was dort liegt |
|---|---|
| `~/Library/Application Support/launchkeeper/quarantine` | was die App ohne Administratorrechte weggenommen hat, und was die Kommandozeile dort ablegt |
| `/Library/Application Support/launchkeeper/quarantine` | was das Hilfsprogramm weggenommen hat; der Ordner gehört root |

Die Ansicht zeigt beide zusammen. Wiederherstellen aus der zweiten läuft über das Hilfsprogramm
und fragt nach Touch ID.

> Einen Eintrag in **deiner** Quarantäne, der Dateien außerhalb deines Benutzerordners bewegt hat
> — meist mit der Kommandozeile angelegt —, stellt das Hilfsprogramm nicht wieder her: Es setzt
> nur zurück, was es selbst verwahrt. Statt **Wiederherstellen…** steht dann ein Satz dazu,
> darunter „Wiederherstellen nur im Terminal:“ und der Befehl (`launchkeeper quarantine restore …
> --apply`) mit **Befehl kopieren**. In der Liste hat ein solcher Eintrag kein Kästchen.

### Endgültig löschen

**Endgültig löschen…** ist die einzige echte Löschung in der App — ein Eintrag nach dem anderen,
nie über Häkchen oder die Warteschlange; nur fällige Einträge lassen sich seit 1.5 nach einer
Rückfrage in einem Zug löschen (siehe unten). Das Blatt zeigt erst den Plan: einen Schritt, der den
Ordner des Eintrags löscht, und wie viele Pfade dabei verschwinden. Darüber steht rot
„Nicht wiederherstellbar: Die Dateien dieses Eintrags werden gelöscht, nicht in den Papierkorb
gelegt. Es gibt danach keinen Rückweg.“ Ausgeführt wird nur mit einem Klick auf **Endgültig
löschen**; die Eingabetaste löst ihn nicht aus.

Einträge des Hilfsprogramms löscht das Hilfsprogramm, mit Touch ID bei jedem Mal. Deine eigenen
löscht die App ohne Administratorrechte — es sei denn, darin liegen Dateien, die nur root löschen
darf; dann nennt das Blatt den Befehl für das Terminal:

```bash
launchkeeper quarantine purge <name>          # zeigt nur den Plan
launchkeeper quarantine purge <name> --apply  # löscht wirklich
```

Welcher Eintrag wohin gehört, steht in [Kapitel 8](08-quarantaene-und-rueckwege.md#endgültig-löschen),
zur Kommandozeile in [Kapitel 10](10-kommandozeile.md).

### Fällige Einträge

Seit 1.5 schlägt LaunchKeeper alte Einträge zum Löschen vor. Ein Eintrag ist **fällig**, wenn er
älter ist als die eingestellte Frist und noch Dateien enthält. Fällige Einträge stehen ganz oben
im Abschnitt **Fällig — älter als N Tage (Größe)** und in keinem anderen.

> **Ein Vorschlag, mehr nicht.** LaunchKeeper löscht nichts von selbst — auch nicht, wenn ein
> Eintrag noch so alt ist.

**Fällige löschen… (N)** in der Symbolleiste fragt erst nach: „N fällige Einträge endgültig
löschen?“, dazu „Das gibt bis zu X frei.“ und „Die Dateien sind danach weg — ohne Rückweg.“
Erst ein Klick auf **Endgültig löschen** führt aus. Die Rückfrage gilt für genau die Einträge,
die beim Klick auf den Knopf fällig waren; was beim Bestätigen nicht mehr fällig oder nicht mehr
da ist, wird übersprungen. Deine eigenen Einträge löscht die App selbst, ohne Touch ID; für die
Einträge der Quarantäne des Systems fragt macOS **einmal** nach Touch ID oder Passwort — für
alle zusammen. Danach steht unter der Einleitung, was geschehen ist, etwa „N Einträge endgültig
gelöscht. Bis zu X frei.“

Nicht dabei sind Einträge deiner Quarantäne, die nur root löschen darf — sie bleiben unter
**Fällig** stehen, zählen aber nicht am Knopf und gehen einzeln im Terminal — und Einträge des
Systems, solange das Hilfsprogramm nicht eingerichtet oder nicht aktuell ist. Die Rückfrage nennt
beides („Nicht dabei (N): …“).

Die Frist stellst du unter Einstellungen › **Quarantäne** › **Zum Löschen vorschlagen** ein: nach
30, 60, 90 (Standard), 180 oder 365 Tagen oder **nie**. „nie“ schaltet den Vorschlag ab. Die
Einstellung gilt auch für die Kommandozeile. Einzelheiten in
[Kapitel 8](08-quarantaene-und-rueckwege.md#fällige-einträge-in-einem-zug-löschen).

## Beobachtung

Die Beobachtung meldet, wenn etwas Neues automatisch starten will oder sich ein Eintrag ändert —
auf Wunsch auch mit geschlossenem Fenster. Die Zahl hinter **Beobachtung** in der Seitenleiste
zählt die neuen und geänderten Einträge, die nicht von LaunchKeeper selbst stammen. Wie du sie einschaltest und was sie meldet, steht in
[Kapitel 7](07-beobachtung.md).

## Warteschlange

In jeder Ansicht haben die Zeilen ein Häkchen. Markierst du welche, steht oben auf der
Detailspalte das **Auswahlfeld** („N markiert“) mit **Zur Warteschlange hinzufügen** und den
passenden Aktionen; **Markierung aufheben** nimmt die Häkchen wieder weg. In der Warteschlange
rechnest du alles mit **Plan prüfen** durch und führst es mit **Alle ausführen** aus — mit einer einzigen Touch-ID-Abfrage für den ganzen Lauf. Die
Zahl hinter **Warteschlange** zählt die offenen Einträge. Alles Weitere in
[Kapitel 6](06-die-warteschlange.md).

## Verlauf

Seit 1.4. Der Verlauf führt auf, was LaunchKeeper wirklich ausgeführt hat: jede Aktion aus der
App, jede über das Hilfsprogramm und jede, die du im Terminal mit `--apply` gestartet hast. Pläne
ohne Ausführung stehen nicht darin. Der Verlauf beginnt mit dem Update auf 1.4 — was davor lief,
steht nur im Protokoll ([Kapitel 10](10-kommandozeile.md#was-app-und-kommandozeile-teilen)).

Die Liste ist nach Tagen gegliedert, der jüngste oben. Jede Zeile zeigt ein Symbol für das
Ergebnis, die Aktion, das Ziel und die Uhrzeit:

| Symbol | Ergebnis | Bedeutung |
|---|---|---|
| grüner Haken | **ausgeführt** | gelaufen und danach überprüft |
| rotes Achteck | **fehlgeschlagen** | gestartet, aber ein Schritt oder die Überprüfung schlug fehl |
| orange Hand | **verweigert** | nichts geändert — eine Sperre, die Vorab-Prüfung oder du selbst hast es angehalten |

Über der Liste stehen drei Auswahlfelder: der **Zeitraum** (7 Tage, 30 Tage, 90 Tage, 12 Monate,
Alles — Standard 30 Tage), die **Aktion** und das **Ergebnis**. **Neu laden** in der
Symbolleiste liest die Dateien erneut, etwa nach einem Lauf im Terminal.

Die Detailspalte einer Zeile nennt Ziel, Ergebnis, Zeit und **Ausgeführt von** (App,
Hilfsprogramm oder Terminal). Bei einem Fehlschlag oder einer Ablehnung steht dort die Meldung
und, wo LaunchKeeper die Ursache kennt, was du tun kannst. Hat die Aktion etwas in die Quarantäne
gelegt oder einen Quarantäne-Eintrag betroffen, führt **In der Quarantäne zeigen** dorthin; gibt
es den Eintrag nicht mehr, steht das da. **Im Inventar zeigen** erscheint, solange der Eintrag
noch im Inventar ist.

Eine abgebrochene Touch-ID-Abfrage ist kein Lauf und steht nicht im Verlauf — ebenso wenig ein
Eintrag, vor dem du die Warteschlange angehalten hast. Aktionen, die du im Terminal als root
startest (`sudo launchkeeper …`), werden nicht eingetragen; die Kommandozeile sagt das dann.

### Wo der Verlauf liegt und wie lange er bleibt

```
~/Library/Application Support/launchkeeper/history/
```

Dort liegt je Monat eine Datei (`2026-12.jsonl`), eine Zeile je Aktion, nur für dich lesbar. App
und Kommandozeile schreiben in dieselben Dateien. Das Hilfsprogramm schreibt nicht in deinen
Benutzerordner; was es ausgeführt hat, trägt die App ein.

Aufbewahrt werden **12 Monate**. Unter Einstellungen › **Verlauf** › **Aufbewahren** stellst du
3, 6, 12 oder 24 Monate oder **unbegrenzt** ein. Ältere Monate werden als Ganzes gelöscht — beim
Ändern der Einstellung sofort, sonst zum Monatswechsel. Würde eine kürzere Einstellung Monate
löschen, fragt LaunchKeeper vorher und nennt den Zeitraum. Die Quarantäne und ihre Einträge bleiben
davon unberührt.

## Weiter

- [Kapitel 4 — Das Hilfsprogramm einrichten](04-das-hilfsprogramm.md)
