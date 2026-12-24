# Einträge ändern

Jede Änderung in LaunchKeeper geht denselben Weg: **erst der Plan, dann dein zweiter Klick, dann
die Prüfung.** Nichts passiert nebenbei, und das meiste lässt sich zurücknehmen.

Dieses Kapitel beschreibt die einzelne Aktion. Viele Einträge auf einmal erledigst du über die
Warteschlange ([Kapitel 6](06-die-warteschlange.md)) — mit denselben Prüfungen.

## Der Ablauf

### 1. Ausführen…

In der Detailspalte stehen unter **Nächste Schritte** die Aktionen, die für diesen Eintrag
möglich sind. Jede hat rechts den Knopf **Ausführen…**. Ein Klick darauf ändert noch nichts — er
öffnet ein Blatt.

### 2. Der Plan

Das Blatt trägt den Namen der Aktion, etwa „Deaktivieren“. Zuerst steht dort „Plan wird berechnet
— das Inventar wird dafür neu gelesen …“: LaunchKeeper rechnet den Plan gegen den **aktuellen**
Stand des Macs, nicht gegen den von vor fünf Minuten.

Dann kommt der Plan unter der Überschrift „Das würde passieren — noch ist nichts geändert:“:

- **jeder Schritt in Worten**, nummeriert,
- darunter **klein der Befehl**, der dafür läuft — zum Nachlesen und Kopieren,
- ein **Schloss** neben jedem Schritt, der Administratorrechte braucht,
- **Hinweise** des Kerns (LaunchKeeperKit): was bleibt, was übersprungen wird, worauf zu achten ist,
- der **Rückweg**: „Rückweg: …“ — wie du die Änderung zurücknimmst.

Lehnt die Prüfung die Aktion ab, steht statt des Plans die **Begründung** mit einer erhobenen Hand
(siehe [Die Prüfung](#die-prüfung)).

### Die Vorab-Prüfung (seit 1.3)

Bevor der Plan angezeigt wird, prüft LaunchKeeper jeden Schritt, ohne etwas zu ändern: Ist die
Datei noch da? Darf sie verschoben werden? Ist sie gesperrt? Läuft der Dienst noch? Was die
Prüfung findet, steht direkt unter dem Schritt:

| Befund unter dem Schritt | Bedeutung | Was du tust |
|---|---|---|
| rot: „Geht so nicht: macOS schützt … Dafür braucht LaunchKeeper Festplattenvollzugriff.“ | der Schritt betrifft Daten einer anderen App in `~/Library/Containers` | [Festplattenvollzugriff geben](#app-reste-und-der-festplattenvollzugriff), LaunchKeeper neu starten |
| rot: „Geht so nicht: … ist gesperrt (Schutzattribut) — erst entsperren.“ | die Datei trägt das Attribut „uchg“ oder „schg“; auch ein Administrator kann sie so nicht verschieben. Beim endgültigen Löschen mit Administratorrechten stört nur „schg“ — „uchg“ hebt das Löschen dort selbst auf | im Finder unter Informationen „Geschützt“ ausschalten oder im Terminal `chflags nouchg <Pfad>` |
| rot: „Geht so nicht: … lässt sich nur mit Administratorrechten ändern.“ | ein Schritt ohne Administratorrechte trifft auf einen Ort, den nur root ändert | den angezeigten Terminal-Befehl verwenden |
| rot: „Schon weg: … — hier ist nichts mehr zu tun.“ | die Datei ist inzwischen verschwunden | Blatt schließen, neu einlesen |
| orange: „Hinweis: … ist noch geladen und läuft bis zur Abmeldung weiter — besser zuerst deaktivieren.“ | die Datei eines noch laufenden Dienstes würde verschoben | geht trotzdem; sauberer ist, den Eintrag zuerst zu deaktivieren |

Bei einem roten Befund ist **Ausführen** gesperrt, und unter dem Plan steht „So nicht ausführbar —
es ist nichts geändert“ mit der Erklärung, dem Knopf **Festplattenvollzugriff öffnen** (wenn das
die Ursache ist) und **Erneut prüfen**. Es läuft kein einziger Schritt, und in der Quarantäne
entsteht kein Eintrag. Ein oranger Hinweis sperrt nichts.

Die Prüfung sieht, was sich ohne Eingriff feststellen lässt. Scheitert ein Schritt trotzdem, greift
wie bisher [die Prüfung danach](#4-die-prüfung-danach).

### 3. Der zweite Klick

Unten stehen **Abbrechen** und **Ausführen**. Braucht der Plan Administratorrechte, heißt der
Knopf **Ausführen (Touch ID)**, und darüber steht „Braucht Administratorrechte — nach dem Klick
fragt macOS nach Touch ID oder deinem Passwort.“

Erst dieser Klick ändert etwas. Während es läuft: „Wird ausgeführt und danach überprüft …“.

### 4. Die Prüfung danach

LaunchKeeper vertraut keinem Rückgabewert. Nach dem Ausführen liest es nach, ob der Eintrag
**wirklich** im erwarteten Zustand ist — launchd fragt es nach dem Zustand des Dienstes, beim
Entfernen sieht es im Dateisystem nach. Das Ergebnis:

| Meldung | Bedeutung |
|---|---|
| „Erledigt und überprüft“ | geändert, und die Änderung ist sichtbar |
| „Nicht vollständig: …“ | ein Schritt ist fehlgeschlagen oder die Prüfung sieht die Änderung nicht |
| Begründung mit erhobener Hand | abgelehnt — nichts ist gelaufen |

Hinweise und Rückweg stehen auch hier. Erkennt LaunchKeeper die Ursache eines Fehlschlags, steht
seit 1.2.1 unter „Nicht vollständig: …“ zusätzlich eine Erklärung in Worten — beim häufigsten Fall,
dem fehlenden Festplattenvollzugriff, mit dem Knopf **Festplattenvollzugriff öffnen**
(siehe [App-Reste und der Festplattenvollzugriff](#app-reste-und-der-festplattenvollzugriff)).

### 5. Fertig

**Fertig** schließt das Blatt. Danach liest LaunchKeeper das Inventar neu ein und lädt App-Reste
und Quarantäne neu, damit alle Ansichten den neuen Stand zeigen.

> Läuft gerade die Warteschlange, bleibt **Ausführen** ausgegraut: „Die Warteschlange läuft
> gerade — danach geht es weiter.“ Zwei Änderungen auf einmal würden sich gegenseitig die Prüfung
> verderben.

## Die Aktionen

| Nächster Schritt | Wo | Was passiert |
|---|---|---|
| **Deaktivieren (umkehrbar)** | Inventar | verhindert den automatischen Start; **Wieder aktivieren** macht es rückgängig |
| **Wieder aktivieren** | Inventar | hebt die Deaktivierung auf |
| **Entfernen** | Inventar, nur bei nachweislich verwaisten Einträgen | nimmt den Rest weg (siehe unten) |
| **In die Quarantäne verschieben** | Inventar, bei funktionierenden Einträgen | deaktiviert und verschiebt die Startdatei in die Quarantäne |
| **Deinstallieren (Vorschau)** | Pakete | verschiebt die unveränderten Dateien eines Pakets in die Quarantäne |
| **Beleg entfernen** | Pakete | vergisst einen Beleg ohne Dateien, Kopie in der Quarantäne |
| **In die Quarantäne verschieben** | App-Reste | verschiebt die Reste einer gelöschten App in die Quarantäne |
| **Wiederherstellen…** | Quarantäne | setzt einen Eintrag der Quarantäne an seinen alten Ort zurück |

### Deaktivieren und aktivieren

Was „deaktivieren“ heißt, hängt davon ab, wer den Schalter des Eintrags hält:

| Art | Deaktivieren | Aktivieren |
|---|---|---|
| LaunchAgent, LaunchDaemon | Sperre bei launchd setzen und den Dienst stoppen | Sperre aufheben |
| App-Erweiterung | auf „nicht verwenden“ stellen | wieder auf „verwenden“ |
| Zeile in deiner crontab | auskommentieren, mit Markierung | Markierung entfernen |
| Anmelde-/Abmelde-Skript | beiseitelegen | zurücklegen |
| Regel der Firewall | eingehende Verbindungen sperren | wieder erlauben |

Ein deaktivierter Eintrag bleibt im Inventar sichtbar, mit dem grauen Pause-Symbol — so findet
**Wieder aktivieren** ihn wieder.

> Eine launchd-Sperre sehen die Systemeinstellungen nicht. Unter Anmeldeobjekte & Erweiterungen
> kann ein so deaktivierter Dienst weiter „an“ zeigen. Die Ansicht **Hintergrund** markiert das
> ([Kapitel 3](03-die-ansichten.md)).

### Entfernen

**Entfernen** gibt es nur für Einträge, die nachweislich nichts mehr tun — das Programm ist weg,
nur die Startdatei ist übrig. Was dann passiert, sagt der Satz unter dem Schritt:

- **„Löscht die verwaiste Startdatei; vorher wird eine Sicherung angelegt.“** — bei einer
  verwaisten Startdatei (`.plist`) in einem der Launch-Ordner. Vor dem Löschen sichert LaunchKeeper
  den ganzen Ordner. Lässt sich diese Sicherung nicht schreiben, wird nichts gelöscht. Der Rückweg
  im Plan nennt die Sicherung.
- **„Verschiebt den Rest in die Quarantäne — jederzeit wiederherstellbar.“** — bei anderen Resten:
  einem Hilfsprogramm, das kein Dienst mehr startet, einem veralteten Startobjekt, einer
  Suchpfad-Datei, deren Ordner alle fehlen.

Etwas, das noch funktioniert, löscht LaunchKeeper nie.

### In die Quarantäne verschieben (funktionierende Einträge)

Soll ein Eintrag, der noch funktioniert, ganz verschwinden, steht nach **Deaktivieren** dieser
Schritt. Er **deaktiviert** den Eintrag und **verschiebt** seine Startdatei in die Quarantäne —
gelöscht wird nichts. Das Programm selbst bleibt.

Weil die Sperre bestehen bleibt, startet der Eintrag auch dann nicht, wenn eine App ihre
Startdatei neu anlegt. Deaktivieren ist der sanftere Schritt und genügt meistens; deshalb steht es
zuerst.

Einträge, die ein Konfigurationsprofil (MDM) verwaltet, bekommen diesen Schritt nicht: Da
entscheidet das Profil.

### App-Reste und der Festplattenvollzugriff

Viele Apps legen ihre Daten in einem eigenen Behälter unter `~/Library/Containers` (oder
`~/Library/Group Containers`) ab. Diese Daten schützt macOS vor anderen Apps — **auch dann noch,
wenn die App selbst gelöscht ist**. Hat LaunchKeeper keinen **Festplattenvollzugriff**, verweigert
macOS das Verschieben des Behälters.

So sieht das aus (seit 1.3 — die [Vorab-Prüfung](#die-vorab-prüfung-seit-13) merkt es, bevor
etwas läuft):

- Im Blatt steht unter dem betroffenen Schritt rot „Geht so nicht: macOS schützt … Dafür braucht
  LaunchKeeper Festplattenvollzugriff.“, **Ausführen** ist gesperrt, und unter dem Plan steht „So
  nicht ausführbar — es ist nichts geändert“ mit dem Knopf **Festplattenvollzugriff öffnen**.
- In der [Warteschlange](06-die-warteschlange.md#fehlgeschlagen-oder-abgelehnt) steht der Eintrag
  nach **Plan prüfen** unter **Fehlgeschlagen oder abgelehnt** mit „abgelehnt:
  Festplattenvollzugriff fehlt — nichts geändert“ und wird nicht gestartet.

Bis 1.2.2 zeigte sich das erst beim Ausführen: „Nicht vollständig: …“ mit der Erklärung „macOS hat
das Verschieben verweigert …“. Diese Meldung gibt es weiter, falls macOS einen Schritt verweigert,
den die Vorab-Prüfung nicht vorhersehen konnte.

Abhilfe:

1. **Festplattenvollzugriff öffnen** — oder von Hand: Systemeinstellungen › Datenschutz &
   Sicherheit › Festplattenvollzugriff.
2. Dort **LaunchKeeper** einschalten (fehlt es in der Liste, mit **+** hinzufügen).
3. **LaunchKeeper neu starten** — macOS gibt die Freigabe erst einem neu gestarteten Programm.
4. Erneut versuchen: im Blatt noch einmal **Ausführen…**, in der Warteschlange **Erneut
   versuchen** und dann **Alle ausführen**.

Ob LaunchKeeper den Zugriff hat, steht in den Einstellungen (⌘,) unter **Festplattenvollzugriff**:
„erteilt“, „nicht erteilt“ oder „nicht feststellbar“.

Den Festplattenvollzugriff zu geben ist deine Entscheidung; LaunchKeeper fragt nicht von sich aus
danach. Ohne ihn lassen sich Reste außerhalb der Behälter — Caches, Einstellungen (`Preferences`)
und Ähnliches — weiter verschieben. Die Reste einer App werden aber als Ganzes verschoben: Hat
eine App einen Behälter, braucht das Verschieben ihrer Reste den Zugriff, und ohne ihn läuft seit
1.3 gar kein Schritt.

Verweigert macOS einen Schritt, den die Vorab-Prüfung nicht vorhersehen konnte, hält der Lauf dort
an. Was davor schon verschoben war, liegt in der Quarantäne (Abschnitt **Unvollständig**,
[Kapitel 8](08-quarantaene-und-rueckwege.md#gruppiert-nach-dem-was-wirklich-dort-liegt)). Hat der
Lauf gar nichts verschoben, behält LaunchKeeper seit LaunchKeeperKit 0.13.1 auch keinen leeren
Quarantäne-Eintrag mehr.

## Die Prüfung

Hinter jeder Aktion steht **dieselbe Prüfung wie bei der Kommandozeile** `launchkeeper`. Sie ist
eine Liste dessen, was erlaubt ist — nicht eine Liste dessen, was verboten ist —, und sie hat keine
Hintertür: Es gibt keinen Schalter, der sie übergeht.

Fest geschützt sind:

- **Einträge von Apple** (`com.apple.*`),
- **alles unter `/System`**,
- Apples eigene Erweiterungen und Programme.

Die App bietet unter **Nächste Schritte** nur an, was diese Prüfung besteht. Abgelehnt werden kann
trotzdem — dann, wenn sich zwischen Einlesen und Plan etwas geändert hat, denn der Plan rechnet mit
dem neuen Stand.

Die Begründungen kommen aus dem Kern (LaunchKeeperKit) und sind englisch. Einige Beispiele:

| Begründung | Was sie heißt |
|---|---|
| „Apple system component (com.apple.*) — read-only by policy“ | ein Eintrag von Apple |
| „not orphaned — a working component must be disabled (reversible), not deleted; …“ | er funktioniert noch — deaktivieren statt entfernen |
| „managed by a configuration profile (MDM) — the profile decides, not launchkeeper“ | ein Profil verwaltet ihn |

Zwei Meldungen kommen von der App selbst:

- „Anmeldung abgebrochen oder abgelehnt — nichts geändert“ — du hast die Touch-ID-Abfrage
  abgebrochen.
- „Das Hilfsprogramm hat nichts ausgeführt — auf dem Mac ist nichts geändert.“ — das
  Hilfsprogramm war nicht erreichbar. Meist hilft **Neu starten und erneut versuchen**: LaunchKeeper
  startet das Hilfsprogramm neu und rechnet den Plan noch einmal. **Einstellungen öffnen** führt zu
  den Einstellungen des Hilfsprogramms.

## Wann Administratorrechte nötig sind

| Braucht Administratorrechte | Braucht keine |
|---|---|
| Systemdienste (LaunchDaemons und andere Dienste der Systemdomäne) | deine eigenen LaunchAgents in `~/Library/LaunchAgents` |
| Dateien in `/Library`, auch LaunchAgents in `/Library/LaunchAgents` | App-Erweiterungen |
| systemweite Anmelde-/Abmelde-Skripte | Zeilen in deiner crontab |
| Regeln der Firewall | App-Reste in `~/Library` |
| Paket-Deinstallationen und das Entfernen von Belegen | Wiederherstellen aus deiner eigenen Quarantäne, wenn alles in deinem Benutzerordner lag |
| Reste außerhalb deines Benutzerordners | |

**Mit Hilfsprogramm** führt LaunchKeeper Schritte mit Administratorrechten darüber aus und fragt
dafür **einmal pro Aktion** nach Touch ID oder deinem Passwort, direkt vor dem Ausführen. Die
Freigabe gilt nur für diese eine Aktion.

**Ohne Hilfsprogramm** zeigt das Blatt den Plan, führt ihn aber nicht aus. Darunter steht
„Braucht Administratorrechte“ mit **Hilfsprogramm einrichten** (oder **In den Systemeinstellungen
erlauben**, wenn es nur noch auf die Freigabe wartet), **Einstellungen öffnen** und „Oder jetzt im
Terminal:“ mit dem fertigen Befehl und **Kopieren**. Im Terminal fragt macOS dann nach deinem
Passwort. Das Einrichten steht in [Kapitel 4](04-das-hilfsprogramm.md).

**Ohne Administratorrechte** läuft alles direkt aus der App. Es kommt keine Abfrage, und das
Hilfsprogramm ist nicht beteiligt.

> **App-Reste in `/Library`** führt die App auch mit Hilfsprogramm nicht mit Administratorrechten
> aus: Ob die App wirklich weg ist, kann nur die App in deiner Sitzung prüfen, nicht ein
> Systemdienst. Das Blatt sagt dann „Diese Aktion führt die App noch nicht mit
> Administratorrechten aus. Im Terminal geht es; dort fragt macOS nach deinem Passwort:“ und nennt
> den Befehl.

## Quarantäne statt Papierkorb

Was LaunchKeeper wegnimmt, **verschiebt** es in die Quarantäne, statt es zu löschen: Reste,
Startdateien funktionierender Einträge, Paketdateien, App-Reste. Von dort holst du es mit
**Wiederherstellen…** zurück ([Kapitel 3](03-die-ansichten.md),
[Kapitel 8](08-quarantaene-und-rueckwege.md)).

Die einzige Ausnahme ist die verwaiste Startdatei beim **Entfernen** — und die wird vorher
gesichert. Endgültig gelöscht wird aus der Quarantäne nur ausdrücklich: in der Ansicht
**Quarantäne** mit **Endgültig löschen…** am einzelnen Eintrag oder im Terminal mit
`launchkeeper quarantine purge`. Seit 1.5 schlägt die Ansicht alte Einträge zum Löschen vor und
löscht sie mit **Fällige löschen…** nach einer Rückfrage in einem Zug — von selbst nie
([Kapitel 8](08-quarantaene-und-rueckwege.md#fällige-einträge-in-einem-zug-löschen)). Seit 1.6
lassen sich angekreuzte Einträge der Quarantäne auch über die Warteschlange löschen; sie fragt
vor dem Lauf noch einmal nach
([Kapitel 8](08-quarantaene-und-rueckwege.md#mehrere-einträge-über-die-warteschlange-löschen)).

## Sicherungen

Bevor LaunchKeeper etwas überschreibt oder löscht, sichert es den Stand:

- vor dem Entfernen einer Startdatei den ganzen Launch-Ordner,
- vor dem Ändern deiner crontab oder der Anmelde-/Abmelde-Skripte deren vollständigen Inhalt.

Die Sicherungen liegen in `~/Library/Application Support/launchkeeper/` (`backups`,
`config-snapshots`). Was das Hilfsprogramm sichert, liegt in
`/Library/Application Support/launchkeeper/`. Wie du eine Sicherung zurückspielst, nennt der
Rückweg im Plan.

## Das Protokoll

Jede Aktion hinterlässt eine Zeile im Protokoll — auch Pläne und Ablehnungen:

| Protokoll | Was darin steht |
|---|---|
| `~/Library/Logs/launchkeeper/operations.log` | was die App ohne Administratorrechte tut; dieselbe Datei wie bei der Kommandozeile |
| `/Library/Logs/launchkeeper/operations.log` | was das Hilfsprogramm mit Administratorrechten tut |

## Hier nicht steuerbar

Manche Schalter verwaltet macOS allein und lässt keine andere App daran: Anmeldeobjekte und
Hintergrunddienste von Apps, Systemerweiterungen, Kernel-Erweiterungen, Konfigurationsprofile,
Datenschutz-Freigaben. Bei solchen Einträgen steht unter **Nächste Schritte** **Hier nicht
steuerbar** mit dem Grund und dem Ort, wo der Schalter liegt.

Das ist keine Lücke, sondern Absicht: LaunchKeeper schreibt nicht in die Hintergrundaufgaben
(Background Task Management, kurz BTM) von macOS. Den Weg zeigt es trotzdem. Markierst du solche Einträge und legst sie mit **Als „Von Hand“
in die Warteschlange** dorthin, steht im Abschnitt **Von Hand** eine Anleitung mit einem Knopf, der
die richtige Stelle der Systemeinstellungen öffnet. Nach **Jetzt prüfen** hakt LaunchKeeper ab,
was sich erledigt hat. Mehr in [Kapitel 6](06-die-warteschlange.md).

### Systemerweiterung mit ihrer App entfernen

Eine Systemerweiterung (Treiber, Netzwerkfilter, VPN, Sicherheitssoftware) entfernt macOS nur
selbst — und zwar dann, wenn der Finder die App, die sie mitbringt, in den Papierkorb legt. Ist
diese App installiert, bietet LaunchKeeper am Eintrag drei Schritte an:

| Schritt | Was passiert |
|---|---|
| **Mit App entfernen** | Nach einer Rückfrage bittet LaunchKeeper den Finder, die App in den Papierkorb zu legen. macOS fragt nach dem Administrator-Passwort und entfernt die Erweiterung. Danach liest LaunchKeeper die Liste der Erweiterungen neu und meldet, was wirklich geschehen ist: entfernt, zum Entfernen beim Neustart vorgemerkt oder noch vorhanden. |
| **App öffnen** | Manche Apps entfernen ihre Erweiterung selbst, meist über einen Knopf „Uninstall“. |
| **App im Finder zeigen** | Für den Weg von Hand: die App selbst in den Papierkorb ziehen. |

Beim ersten Mal fragt macOS, ob LaunchKeeper den Finder steuern darf. Lehnst du ab, ändert sich
nichts; die Erlaubnis lässt sich unter Systemeinstellungen › Datenschutz & Sicherheit ›
Automation nachholen. Gelöscht wird nichts: Die App liegt im Papierkorb und lässt sich
zurücklegen — ihre Erweiterung muss sie danach neu anmelden. Geräte, die den Treiber brauchen,
funktionieren ohne ihn nicht mehr. Fehlt die App schon, bleibt der Eintrag **Hier nicht
steuerbar**: Dann hilft nur, die App neu zu installieren und sie anschließend zu entfernen.

## Weiter

- [Kapitel 6 — Die Warteschlange](06-die-warteschlange.md)
