import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'engine/models.dart';
import 'engine/pairing.dart';

/// App language. English by default; Hebrew is optional and also flips the
/// layout to right-to-left. Same pattern as Judgemon's l10n.dart.
class Lang extends ChangeNotifier {
  Lang._();
  static final instance = Lang._();
  static const key = 'zira.lang';

  String code = 'en';
  bool get he => code == 'he';
  TextDirection get direction => he ? TextDirection.rtl : TextDirection.ltr;

  Future<void> load() async {
    final p = await SharedPreferences.getInstance();
    code = p.getString(key) == 'he' ? 'he' : 'en';
    notifyListeners();
  }

  Future<void> toggle() async {
    code = he ? 'en' : 'he';
    notifyListeners();
    final p = await SharedPreferences.getInstance();
    await p.setString(key, code);
  }
}

/// All UI strings. `S.t` follows [Lang.instance]. The engine stays
/// language-free; anything it returns as data is formatted here.
class S {
  static S get t => Lang.instance.he ? const S._he() : const S._en();

  final bool he;
  const S._en() : he = false;
  const S._he() : he = true;

  String _(String en, String heb) => he ? heb : en;

  // ---------------------------------------------------------------- app
  String get appName => 'Duel Network';
  String get langButton => _('עב', 'EN');
  String get langTooltip => _('עברית', 'English');
  String get tournaments => _('Tournaments', 'טורנירים');
  String get gameTools => _('Game tools', 'כלי משחק');

  // ---------------------------------------------------------------- common
  String get ok => _('OK', 'אישור');
  String get close => _('Close', 'סגירה');
  String get cancel => _('Cancel', 'ביטול');
  String get save => _('Save', 'שמירה');
  String copied(String what) => _('$what copied — ready to paste in WhatsApp', '$what הועתק — אפשר להדביק בוואטסאפ');
  String get vs => _('vs', 'נגד');
  String get opponent => _('Opponent', 'היריב');
  String get dropped => _('Dropped', 'פרש');
  String get none => _('None', 'בלי');
  String top(int n) => _('Top $n', 'טופ $n');
  String round(int n) => _('Round $n', 'סיבוב $n');
  String roundOf(int n, int of) => _('Round $n/$of', 'סיבוב $n/$of');
  String roundOutOf(int n, int of) => _('Round $n of $of', 'סיבוב $n מתוך $of');
  String players(int n) => _(n == 1 ? '1 player' : '$n players', '$n שחקנים');
  String pts(int n) => _('$n pts', '$n נק׳');
  String get swiss => _('Swiss', 'סוויס');
  String get roundRobin => _('Round robin', 'ראונד רובין');
  String get topCut => _('Top cut', 'טופ קאט');
  String get topCutOption => _('Top cut', 'טופ קאט');
  String get settings => _('Settings', 'הגדרות');
  String get tournamentName => _('Tournament name', 'שם הטורניר');
  String get playerName => _('Player name', 'שם השחקן');

  /// Bracket round by how many players are in it.
  String topRoundName(int players) => switch (players) {
    2 => _('Final', 'גמר'),
    4 => _('Semifinals', 'חצי גמר'),
    8 => _('Quarterfinals', 'רבע גמר'),
    _ => top(players),
  };

  /// Round label for chips, headers and copied text.
  String roundLabel(Round r) => r.stage == Stage.swiss ? round(r.number) : topRoundName(topRoundSize(r));

  /// "2-1", "Draw" etc. from player 1's point of view.
  String scoreText(MatchResult r, {required int bestOf}) {
    switch (r.outcome) {
      case Outcome.doubleLoss:
        return doubleLoss;
      case Outcome.draw:
        return bestOf > 1 ? '${r.g1}-${r.g2} ${draw.toLowerCase()}' : draw;
      case Outcome.p1:
      case Outcome.p2:
        return bestOf > 1 ? '${r.g1}-${r.g2}' : (r.outcome == Outcome.p1 ? '1-0' : '0-1');
    }
  }

  String get draw => _('Draw', 'תיקו');
  String get doubleLoss => _('Double loss', 'הפסד כפול');
  String get doubleLossShort => _('Double\nloss', 'הפסד\nכפול');

  // ---------------------------------------------------------------- tournaments list
  String get copyBackup => _('Copy a backup of all tournaments', 'העתקת גיבוי של כל הטורנירים');
  String get restoreBackup => _('Restore a backup from the clipboard', 'שחזור גיבוי מהלוח');
  String get newTournament => _('New tournament', 'טורניר חדש');
  String get noTournaments => _('No tournaments yet', 'עוד אין טורנירים');
  String get noTournamentsBody => _(
    'Open a tournament, add players, and the app pairs, ranks and works out the prizes.',
    'פתחו טורניר, הוסיפו שחקנים, והאפליקציה תזווג, תדרג ותחשב פרסים.',
  );
  String get noTournamentsOnlineBody => _(
    'Playing? Enter the code from the host above. Running an event? Tap New tournament.',
    'באתם לשחק? הקלידו למעלה את הקוד מההוסט. מארגנים טורניר? לחצו על טורניר חדש.',
  );
  String get backupWhat => _('Backup', 'הגיבוי');
  String restored(int n) => _(n == 1 ? 'Restored 1 tournament' : 'Restored $n tournaments', 'שוחזרו $n טורנירים');
  String get badBackup => _(
    'The clipboard has no valid backup. Copy a backup from the app first.',
    'בלוח אין גיבוי תקין. העתיקו קודם גיבוי מהאפליקציה.',
  );
  String deleteTitle(String name) => _('Delete "$name"?', 'למחוק את "$name"?');
  String get deleteBody =>
      _('All rounds and results will be deleted. This cannot be undone.', 'כל הסיבובים והתוצאות יימחקו. אי אפשר לבטל.');
  String get delete => _('Delete', 'מחיקה');
  String get statusFinished => _('Finished', 'הסתיים');
  String get statusRegistration => _('Registration', 'הרשמה');

  // ---------------------------------------------------------------- create
  String defaultTournamentName(int day, int month) => _('Tournament $day.$month', 'טורניר $day.$month');
  String get format => _('Format', 'שיטה');
  String get rrExplain => _(
    'Everyone plays everyone else once. Good for small groups (up to ~10).',
    'כל שחקן משחק נגד כל השאר פעם אחת. מתאים לקבוצות קטנות (עד ~10).',
  );
  String get swissExplain => _(
    'Each round you play someone on the same points, never the same opponent twice. The Bandai event system.',
    'בכל סיבוב משחקים מול שחקנים עם אותו ניקוד, בלי משחק חוזר. השיטה של טורנירי Bandai.',
  );
  String get playersTitle => _('Players', 'שחקנים');
  String get playersHint => _(
    'One name per line (you can paste a list)\nPlayers can also be added later',
    'שם בכל שורה (אפשר להדביק רשימה)\nאפשר להוסיף שחקנים גם אחר כך',
  );
  String get swissRounds => _('Swiss rounds', 'סיבובי סוויס');
  String recommendedFor(int n, int r) => _('Recommended for $n players: $r', 'מומלץ ל-$n שחקנים: $r');
  String get rounds => _('Rounds', 'סיבובים');
  String get setByPlayers => _('Set by the number of players', 'נקבע לפי מספר השחקנים');
  String topCutUsual(int n, int top) => _(
    'Knockout between the leaders. Usual for $n players: Top $top',
    'נוקאאוט בין המובילים. מקובל ל-$n שחקנים: טופ $top',
  );
  String get topCutExplain => _('Knockout between the leaders after the rounds', 'נוקאאוט בין המובילים אחרי הסיבובים');
  String get gamesPerRound => _('Games per match', 'משחקים בסיבוב');
  String get gamesPerTop => _('Games per top-cut match', 'משחקים בטופ קאט');
  String get thirdPlaceMatch => _('3rd-place match', 'משחק על המקום השלישי');
  String get roundTime => _('Round time', 'זמן סיבוב');
  String get overtime => _('Overtime', 'תוספת זמן (overtime)');
  String get overtimeExplain => _('Counted after the round time runs out', 'נספרת אחרי שזמן הסיבוב נגמר');
  String get createNoPlayers => _('Create (players can be added later)', 'יצירה (שחקנים אפשר להוסיף אחר כך)');
  String createWith(int n) => _('Create tournament with $n players', 'יצירת טורניר עם $n שחקנים');

  // ---------------------------------------------------------------- tournament screen
  String active(int n) => _('$n active', '$n פעילים');
  String get tabPlayers => _('Players', 'שחקנים');
  String get tabRounds => _('Rounds', 'סיבובים');
  String get tabStandings => _('Standings', 'דירוג');
  String get tabBracket => _('Top cut', 'טופ קאט');
  String get tabPrizes => _('Prizes', 'פרסים');
  String get tournamentOver => _('Tournament finished', 'הטורניר הסתיים');
  String champion(String name) => _('Champion: $name', 'אלוף: $name');
  String get needTwoPlayers => _('At least 2 players needed', 'צריך לפחות 2 שחקנים');
  String get startTournament => _('Start the tournament · Round 1', 'התחלת הטורניר · סיבוב 1');
  String missingResults(int n) =>
      n == 1 ? _('1 result missing', 'חסרה תוצאה אחת') : _('$n results missing', 'חסרות $n תוצאות');
  String pairRound(int n) => _('Pair round $n', 'זיווג סיבוב $n');
  String startTop(int n) => _('Start top $n', 'התחלת טופ $n');
  String create(String what) => _('Create $what', 'יצירת $what');
  String get finishTournament => _('Finish the tournament · final standings', 'סיום הטורניר ודירוג סופי');

  // ---------------------------------------------------------------- settings sheet
  String get tournamentSettings => _('Tournament settings', 'הגדרות טורניר');
  String get name => _('Name', 'שם');
  String recommendedPlayed(int r, int played) =>
      _('Recommended: $r${played > 0 ? ' · $played played' : ''}', 'מומלץ: $r${played > 0 ? ' · שוחקו $played' : ''}');
  String get rrRoundsBySchedule => _('The number of rounds is set by the players', 'מספר הסיבובים נקבע לפי השחקנים');
  String get topAlreadyStarted => _('The top cut has already started', 'הטופ כבר התחיל');
  String get tournamentFinishedLocked => _('The tournament has finished', 'הטורניר הסתיים');
  String get omwFloor => _('OMW% floor', 'רצפה ל-OMW%');
  String get omwFloorExplain => _(
    'The lowest win rate counted for a weak opponent when working out the tiebreaker. Default 33%.',
    'אחוז הנצחונות המינימלי שנספר ליריב חלש בחישוב שובר השוויון. ברירת מחדל 33%.',
  );
  String get tiebreakExplain => _(
    'Tiebreakers in order: points › OMW% (opponents\' average win rate) › OOMW% (opponents\' average OMW) › random draw. Win 3, draw (including 0-0) 1, loss 0, a BYE counts as a win.',
    'שוברי שוויון לפי סדר: קודם נקודות, ואז OMW (ממוצע אחוזי הנצחון של היריבים), ואז OOMW (ממוצע ה-OMW של היריבים), ולבסוף הגרלה. נצחון 3, תיקו (כולל 0-0) 1, הפסד 0, BYE נחשב נצחון.',
  );

  // ---------------------------------------------------------------- rounds tab
  String get notStarted => _('The tournament hasn\'t started yet', 'הטורניר עוד לא התחיל');
  String get notStartedBody => _(
    'When all the players are registered, tap "Start the tournament" below and the round 1 pairings appear here.',
    'כשכל השחקנים רשומים, לחצו על "התחלת הטורניר" למטה והזיווג של סיבוב 1 יופיע כאן.',
  );
  String get complete => _('Complete', 'הושלם');
  String openMatches(int n) => _('$n open', '$n פתוחים');
  String get copyPairings => _('Copy pairings', 'העתקת זיווגים');
  String get pairingsWhat => _('Pairings', 'הזיווג');
  String get repaired => _('Round paired again', 'הסיבוב זווג מחדש');
  String undoTitle(String round) => _('Undo $round?', 'לבטל את $round?');
  String get undoBody =>
      _('The pairings will be deleted and you can create them again.', 'הזיווג יימחק ותוכלו ליצור אותו שוב.');
  String get repair => _('Pair again', 'זיווג מחדש');
  String get undoRound => _('Undo the round', 'ביטול הסיבוב');
  String get dropTitle => _('Drop before the next round', 'פרישה לפני הסיבוב הבא');
  String get dropBody => _(
    'The player finishes the current round (the result is kept) and won\'t be paired again.',
    'השחקן מסיים את הסיבוב הנוכחי (התוצאה נשמרת) ולא יזווג יותר.',
  );
  String get droppedNotPaired => _('Dropped — won\'t be paired next round', 'פרש — לא יזווג בסיבוב הבא');
  String get stillPlaying => _('Still in the tournament', 'ממשיך בטורניר');
  String get thirdPlaceTag => _('3rd place', 'מקום 3');
  String table(int n) => _('Table $n', 'שולחן $n');
  String get autoWin => _('Automatic win', 'נצחון אוטומטי');
  String get drop => _('Drop', 'פרישה');

  // ---------------------------------------------------------------- players tab
  String get lateEntry =>
      _('Late entry — joins from the next round on 0 points', 'נוסף באיחור — ישתתף מהסיבוב הבא עם 0 נקודות');
  String get add => _('Add', 'הוספה');
  String get noPlayers => _('No players yet', 'אין עדיין שחקנים');
  String get noPlayersBody => _(
    'Type a name and tap Add. You can also paste a list, one name per line.',
    'הקלידו שם ולחצו הוספה. אפשר גם להדביק רשימה, שם בכל שורה.',
  );
  String get rename => _('Rename', 'שינוי שם');
  String get undrop => _('Back into the tournament', 'החזרה לטורניר');
  String get dropFromTournament => _('Drop from the tournament', 'פרישה מהטורניר');
  String get remove => _('Remove', 'הסרה');
  String removePlayerTitle(String name) => _('Remove $name?', 'להסיר את $name?');
  String get removePlayerBody =>
      _('They can join again with the tournament code.', 'אפשר יהיה להצטרף שוב עם קוד הטורניר.');
  String get removePlayerBlock => _('Block from joining again', 'לחסום הצטרפות חוזרת');
  String dropPlayerTitle(String name) => _('Drop $name', 'פרישה של $name');
  String get dropPlayerBody => _(
    'The player won\'t be paired in later rounds. Results already reported stay and count towards the opponents\' tiebreakers.',
    'השחקן לא יזווג בסיבובים הבאים. התוצאות שכבר נרשמו נשארות ונספרות לשוברי השוויון של היריבים.',
  );

  // ---------------------------------------------------------------- standings
  String get noStandings => _('No standings yet', 'אין דירוג עדיין');
  String get noStandingsBody => _('Add players and start a round.', 'הוסיפו שחקנים והתחילו סיבוב.');
  String get beforeRound1 => _('Before round 1', 'לפני סיבוב 1');
  String afterRounds(int n, bool last) => _(
    'After ${n == 1 ? '1 round' : '$n rounds'}${last ? ' (final)' : ''}',
    'אחרי $n סיבובים${last ? ' (סופי)' : ''}',
  );
  String get copyStandings => _('Copy standings', 'העתקת דירוג');
  String get standingsWhat => _('Standings', 'הדירוג');
  String cutMarked(int n) => _(
    'Marked in yellow: would make the top $n if the event ended now',
    'מסומנים בצהוב: עולים לטופ $n אם הטורניר היה נגמר עכשיו',
  );
  String get colPlayer => _('Player', 'שחקן');
  String get colPts => _('Pts', 'נק׳');
  String get colRecord => _('W-L', 'מאזן');
  String get standingsLegend => _(
    'Order: points › OMW% › OOMW% › fixed random draw. Win 3 · draw 1 · loss 0 · BYE = win.',
    'סדר הדירוג: קודם נקודות, ואז OMW, ואז OOMW, ולבסוף הגרלה קבועה. נצחון 3 · תיקו 1 · הפסד 0 · BYE = נצחון.',
  );
  String standingsHeader(String name) => _('$name — standings', '$name — דירוג');
  String get droppedTag => _('[dropped]', '[פרש]');

  // ---------------------------------------------------------------- bracket
  String get noTopCut => _('No top cut', 'אין טופ קאט');
  String get noTopCutBody => _(
    'You can turn on a top cut in the settings (the sliders icon at the top).',
    'אפשר להפעיל טופ קאט בהגדרות (סמל המחוונים למעלה).',
  );
  String get tournamentChampion => _('Tournament champion', 'אלוף הטורניר');
  String get bracketPreview => _(
    'Preview from the current standings. The pairings are set when you start the top cut.',
    'תצוגה מקדימה לפי הדירוג הנוכחי. הזיווג ייקבע כשתתחילו את הטופ קאט.',
  );

  // ---------------------------------------------------------------- prizes
  String get prizePool => _('Prize pool', 'קופת הפרסים');
  String get money => _('Money ₪', 'כסף ₪');
  String get packsOption => _('Packs', 'חבילות');
  String get entryFee => _('Entry fee', 'דמי השתתפות');
  String get packsPerPlayer => _('Packs per player', 'חבילות לשחקן');
  String get addedToPool => _('Added to the pool', 'תוספת לקופה');
  String get playerCount => _('Number of players', 'מספר שחקנים');
  String get organiserCut => _('Organiser\'s cut', 'עמלת מארגן');
  String organiserKeeps(String amount) => _('The organiser keeps $amount', 'נשאר למארגן $amount');
  String get rounding => _('Round amounts', 'עיגול סכומים');
  String roundTo(String amount) => _('To $amount', 'לכל $amount');
  String get splitTies => _('Equal split in the top cut', 'חלוקה שווה בטופ קאט');
  String get splitTiesExplain => _(
    'Players knocked out at the same stage (3-4, 5-8) get the same amount',
    'מי שהודחו באותו שלב (3-4, 5-8) מקבלים אותו סכום',
  );
  String get byPoints => _('Same points, same prize', 'אותו ניקוד, אותו פרס');
  String get byPointsExplain => _(
    'Players on the same points share their places\' prizes equally. What can\'t be split goes by the tiebreakers.',
    'שחקנים עם אותו ניקוד מחלקים שווה את הפרסים של המקומות שלהם. מה שלא מתחלק הולך לפי שוברי השוויון.',
  );
  String get adjustByHand => _('Adjust by hand', 'התאמה ידנית');
  String get adjustDone => _('Done', 'סיום');
  String get adjustReset => _('Back to the table', 'חזרה לחישוב');
  String get adjustHint => _(
    'Move prizes between players with − and +. Keep the total equal to the pool.',
    'העבירו פרסים בין שחקנים עם − ו-+. שמרו שהסך יהיה שווה לקופה.',
  );
  String adjustBalanced(String amount) => _('Balanced — $amount handed out', 'מאוזן — חולקו $amount');
  String adjustLeft(String amount) => _('$amount still to hand out', 'נשארו לחלק $amount');
  String adjustOver(String amount) => _('$amount over the pool', 'חריגה של $amount מהקופה');
  String wasAmount(String amount) => _('was $amount', 'במקור $amount');
  String get unbalancedTitle => _('The prizes don\'t add up', 'הפרסים לא מסתכמים');
  String unbalancedBody(String given, String pool) => _(
    'The hand-set prizes total $given but the pool is $pool. Send anyway?',
    'הפרסים שנקבעו ידנית מסתכמים ב-$given אבל הקופה היא $pool. לשלוח בכל זאת?',
  );
  String poolFormula(int players, String fee) => _('$players players × $fee', '$players שחקנים × $fee');
  String get toHandOut => _('to hand out', 'לחלוקה');
  String get split => _('Split', 'חלוקה');
  String total(String v) => _('Total $v', 'סה״כ $v');
  String get presetWinnerTakesAll => _('Winner takes all', 'מנצח לוקח הכל');
  String presetEven(int n) => _('Even ×$n', 'שווה ×$n');
  String presetStepped(int n) => _('Stepped ×$n', 'מדורג ×$n');
  String get over100 => _(
    'The percentages add up to more than 100% — the amounts exceed the pool.',
    'האחוזים עוברים את 100% — הסכומים גדולים מהקופה.',
  );
  String leftUnsplit(String pct) => _('$pct% left unassigned.', 'נשארו $pct% שלא מחולקים.');
  String get balance => _('Balance to 100%', 'איזון ל-100%');
  String get colPlace => _('Place', 'מקום');
  String get colPercent => _('%', 'אחוז');
  String get colAmount => _('Amount', 'סכום');
  String get place => _('Place', 'מקום');
  String notHandedOut(String amount) => _('Not handed out: $amount', 'לא חולק: $amount');
  String get standaloneNote => _(
    'Standalone calculator. Inside a tournament the table fills in names from the final standings.',
    'מחשבון עצמאי. בתוך טורניר הטבלה מתמלאת בשמות לפי הדירוג הסופי.',
  );
  String get finalNote =>
      _('Standings are final. The names in the table are the winners.', 'הדירוג סופי. השמות בטבלה הם הזוכים.');
  String get liveNote => _(
    'Names follow the current standings and update until the event ends.',
    'השמות לפי המצב הנוכחי ויתעדכנו עד סוף הטורניר.',
  );
  String get copyPrizes => _('Copy the prize table', 'העתקת טבלת הפרסים');
  String get prizesWhat => _('Prize table', 'טבלת הפרסים');
  String get prizeSplitHeader => _('Prize split', 'חלוקת פרסים');
  String prizesHeader(String name) => _('$name — prizes', '$name — פרסים');
  String poolLine(String amount) => _('Pool to hand out: $amount', 'קופה לחלוקה: $amount');

  /// Amount in the prize unit: "₪120" or "12 packs".
  String amount(String unit, double v) {
    final s = v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(2);
    if (unit == PrizeConfig.ils) return '₪$s';
    return _(v == 1 ? '$s pack' : '$s packs', '$s חבילות');
  }

  // ---------------------------------------------------------------- result sheet
  String won(String name) => _('$name won', '$name ניצח');
  String drawScore(String score) => _('Draw $score', 'תיקו $score');
  String get drawNote => _(
    'Draw = a point each. 0-0 when time ran out and no game was decided.',
    'תיקו = נקודה לכל שחקן. 0-0 כשנגמר הזמן ואף משחק לא הוכרע.',
  );
  String get topTimeoutRule => _(
    'Top cut: when time runs out — turn 0 plus one more turn (if on the first player\'s turn) or two (if on the second player\'s). Then decide by: more security cards › more cards in deck › more Digimon in play › more cards in hand › random.',
    'טופ קאט: כשהזמן נגמר — תור 0 ועוד תור (אם בתור הראשון) או שניים (אם בתור השני). אחר כך מכריעים לפי: יותר קלפי סקיוריטי, ואז יותר קלפים בחפיסה, ואז יותר דיג׳ימונים בשטח, ואז יותר קלפים ביד, ואז הגרלה.',
  );
  String get clearResult => _('Clear the result', 'מחיקת התוצאה');

  // ---------------------------------------------------------------- timer
  String get timeLeft => _('Time left', 'זמן שנותר');
  String roundClock(int minutes, int ot) => _('Round clock · $minutes′ + $ot′', 'שעון סיבוב · $minutes′ + $ot′');
  String get overtimeLabel => _('Overtime', 'תוספת זמן (overtime)');
  String get timeUp => _('Time\'s up', 'הזמן נגמר');
  String get fullScreen => _('Full screen', 'מסך מלא');
  String get addMinute => _('One more minute', 'דקה נוספת');
  String get reset => _('Reset', 'איפוס');
  String get tapToPause => _('Tap to pause', 'הקישו כדי לעצור');
  String get tapToStart => _('Tap to start', 'הקישו כדי להפעיל');
  String overtimeCaption(int n) => _('OVERTIME — $n extra minutes', 'OVERTIME — $n דקות תוספת');
  String get timeUpCaption => _('Time\'s up — finish the current action', 'הזמן נגמר — מסיימים את הפעולה הנוכחית');

  // ---------------------------------------------------------------- tools
  String get memoryGauge => _('Memory gauge', 'מד זיכרון');
  String get memoryGaugeBody => _(
    'Digimon memory gauge for two players, with the phone lying between you.',
    'Memory gauge לדיג׳ימון לשני שחקנים, כשהטלפון מונח ביניכם.',
  );
  String get dice => _('Dice', 'קוביות');
  String get diceBody => _('Includes "who goes first"', 'כולל "מי מתחיל"');
  String get coin => _('Coin', 'מטבע');
  String get coinBody => _('Heads or tails', 'עץ או פלי');
  String get rps => _('Rock paper scissors', 'אבן נייר ומספריים');
  String get rpsBody => _('Two players or against the phone', 'שני שחקנים או נגד הטלפון');
  String get prizeCalculator => _('Prize calculator', 'מחשבון פרסים');
  String get prizeCalculatorBody => _('Without a tournament', 'בלי טורניר');
  String get digimonRules => _('Digimon rules', 'חוקי דיג׳ימון');
  String get digimonRulesBody => _(
    'Rule manual, Comprehensive Rules, glossary and the banned card list.',
    'חוברת החוקים, Comprehensive Rules, מילון מונחים ורשימת הקלפים האסורים.',
  );

  // dice
  String get tieRollAgain => _('Tie — roll again', 'שוויון — מטילים שוב');
  String get blueFirst => _('Blue goes first', 'שחקן כחול מתחיל');
  String get orangeFirst => _('Orange goes first', 'שחקן כתום מתחיל');
  String get whoFirst => _('Who goes first?', 'מי מתחיל?');
  String get freeRoll => _('Free roll', 'הטלה חופשית');
  String get howMany => _('How many:', 'כמה:');
  String get roll => _('Roll', 'הטלה');
  String get tapToRoll => _('Tap anywhere to roll', 'הקישו בכל מקום להטלה');
  String get blue => _('Blue', 'כחול');
  String get orange => _('Orange', 'כתום');
  String get firstRollHelp =>
      _('Each player rolls a die. The higher one goes first.', 'כל שחקן מקבל קובייה. הגבוהה מתחילה.');

  // coin
  String get heads => _('Heads', 'עץ');
  String get tails => _('Tails', 'פלי');
  String get headsLetter => _('H', 'ע');
  String get tailsLetter => _('T', 'פ');
  String coinTally(int h, int t, int n) => _('Heads $h · tails $t  (last $n)', 'עץ $h · פלי $t  ($n אחרונות)');
  String get flip => _('Flip the coin', 'הטלת מטבע');

  // rock paper scissors
  List<String> get hands => he ? const ['אבן', 'נייר', 'מספריים'] : const ['Rock', 'Paper', 'Scissors'];
  List<String> get countdown =>
      he ? const ['אבן...', 'נייר...', 'מספריים!'] : const ['Rock...', 'Paper...', 'Scissors!'];
  String get you => _('You', 'אתם');
  String get phone => _('Phone', 'הטלפון');
  String get resetScore => _('Reset score', 'איפוס ניקוד');
  String get twoPlayers => _('Two players', 'שני שחקנים');
  String get vsPhone => _('Against the phone', 'נגד הטלפון');
  String draws(int n) => _('Draws $n', 'תיקו $n');
  String get pickHand => _('Pick a hand', 'בחרו יד');
  String pickSecret(String who) =>
      _('$who\'s turn to pick — don\'t let the other player see', 'תור $who לבחור — בלי שהשני יראה');
  String passPhone(String a, String b) => _('$a has picked. Pass the phone to $b.', '$a בחר. מעבירים את הטלפון ל$b.');
  String iAm(String b) => _('I\'m $b — continue', 'אני $b — להמשיך');
  String get drawBang => _('Draw!', 'תיקו!');
  String get youWin => _('You win!', 'ניצחתם!');
  String wins(String who) => _('$who wins!', '$who ניצח!');
  String get playAgain => _('Play again', 'עוד סיבוב');

  // memory gauge
  String get bluePlayer => _('Blue player', 'שחקן כחול');
  String get orangePlayer => _('Orange player', 'שחקן כתום');
  static const defaultNames = {'Blue player', 'שחקן כחול', 'Orange player', 'שחקן כתום'};
  String turnOf(String name) => _('$name\'s turn', 'התור של $name');
  String goesFirst(String name) => _('$name goes first', '$name מתחיל');
  String get newGameRoll => _('New game — roll for who goes first', 'משחק חדש — הגרלה מי מתחיל');
  String newGameFirst(String name) => _('New game — $name goes first', 'משחק חדש — $name מתחיל');
  String get resetWins => _('Reset wins', 'איפוס ניצחונות');
  String rolled(int a, int b, String name) => _('🎲 $a vs $b — $name goes first', '🎲 $a מול $b — $name מתחיל');
  String gameWonTitle(String name) => _('$name won the game', '$name ניצח במשחק');
  String get gameWonBody =>
      _('A win is added and a new game starts. Who goes first?', 'יתווסף ניצחון ויתחיל משחק חדש. מי מתחיל?');
  String get pay => _('Pay', 'לשלם');
  String get payHowMuch => _('Pay how much?', 'כמה לשלם?');
  String get exit => _('Exit', 'יציאה');
  String get undo => _('Undo', 'ביטול פעולה');
  String get newGame => _('New game', 'משחק חדש');
  String turnNumber(int n) => _('Turn $n', 'תור $n');
  String get yourTurn => _('Your turn', 'התור שלך');
  String get waiting => _('Waiting', 'ממתין');
  String get longPressWin => _('Long press: game won', 'לחיצה ארוכה: ניצחון במשחק');
  String get memory => _('Memory', 'זיכרון');
  String get endTurn => _('End turn', 'סיום תור');

  // rules links
  String get lightLook => _('Light theme', 'ערכה בהירה');
  String get darkLook => _('Dark theme', 'ערכה כהה');
  String get about => _('About', 'אודות');
  String get aboutTagline => _('Tournament manager', 'ניהול טורנירים');
  String versionLabel(String v) => _('Version $v', 'גרסה $v');
  String get builtWith => _('Built with', 'נבנה עם');
  String get sourceCode => _('Source code', 'קוד המקור');
  String get privacyPolicy => _('Privacy policy', 'מדיניות פרטיות');
  String get fanMadeNotice => _(
    'Duel Network is an independent, fan-made tool. It is not affiliated with or endorsed by Bandai. '
        'Digimon Card Game is a trademark of its respective owner.',
    'Duel Network הוא כלי עצמאי שנבנה על ידי מעריץ. הוא אינו קשור ל-Bandai ואינו מטעמה. '
        'Digimon Card Game הוא סימן מסחרי של בעליו.',
  );
  String get cantOpenLink => _('Couldn\'t open the link', 'לא הצלחנו לפתוח את הקישור');
  String get rulesFooter => _(
    'The documents are in English, from Bandai\'s official site. The links always open the current version.',
    'המסמכים באנגלית, מהאתר הרשמי של Bandai. הקישורים פותחים תמיד את הגרסה העדכנית.',
  );
  String get ruleManual => _('Rule Manual', 'Rule Manual — חוברת החוקים');
  String get ruleManualBody => _(
    'The basic rules in plain language, with examples. Good for beginners.',
    'החוקים הבסיסיים בצורה פשוטה, עם דוגמאות. מתאים למתחילים.',
  );
  String get comprehensive => 'Comprehensive Rules';
  String get comprehensiveBody => _(
    'The full, exact rules for every situation — for judges and disputes.',
    'החוקים המלאים והמדויקים לכל מצב — לשופטים ולמחלוקות.',
  );
  String get glossary => _('Glossary', 'Glossary — מילון מונחים');
  String get glossaryBody =>
      _('Terms and keyword effects explained.', 'הסבר על מונחים ומילות מפתח של אפקטים (Keyword effects).');
  String get banned => _('Banned & restricted cards', 'קלפים אסורים ומוגבלים');
  String get bannedBody => _('The current Banned / Restricted list.', 'רשימת ה-Banned / Restricted העדכנית.');
  String get ruleChanges => _('Rule changes', 'שינויי חוקים');
  String get ruleChangesBody =>
      _('Official announcements of rulings and rule changes.', 'הודעות רשמיות על שינויי פסיקה וחוקים.');
  String get floorRules => 'Floor Rules';
  String get floorRulesBody => _('Conduct and procedures at official events.', 'כללי התנהגות ונהלים בטורנירים רשמיים.');
  String get allRules => _('The full official rules page', 'כל עמוד החוקים הרשמי');
  String get allRulesBody => _('Including Q&A and more documents.', 'כולל Q&A ומסמכים נוספים.');

  // ---------------------------------------------------------------- account
  String get signIn => _('Sign in', 'התחברות');
  String get signInGoogle => _('Continue with Google', 'המשך עם Google');
  String get email => _('Email', 'אימייל');
  String get password => _('Password', 'סיסמה');
  String get displayNameLabel => _('Your name', 'השם שלך');
  String get register => _('Create account', 'יצירת חשבון');
  String get haveAccount => _('I have an account', 'יש לי חשבון');
  String get noAccount => _('New here? Create an account', 'חדש כאן? יצירת חשבון');
  String get forgotPassword => _('Forgot password?', 'שכחתי סיסמה');
  String get resetSent => _('Reset link sent — check your email', 'נשלח קישור לאיפוס — בדוק את האימייל');
  String get signInNeeded => _('Sign in to run and join tournaments', 'התחבר כדי לנהל טורנירים ולהצטרף אליהם');
  String get account => _('Account', 'חשבון');
  String get signOut => _('Sign out', 'התנתקות');
  String get deleteAccount => _('Delete account', 'מחיקת חשבון');
  String get deleteAccountBody =>
      _('Your account is deleted. Your name stays in past tournaments.', 'החשבון יימחק. השם שלך יישאר בטורנירים שהיו.');
  String get signInAgain => _('Please sign in again, then delete.', 'צריך להתחבר שוב ואז למחוק.');
  String authError(String code) => switch (code) {
    'invalid-credential' ||
    'wrong-password' ||
    'user-not-found' => _('Wrong email or password', 'אימייל או סיסמה שגויים'),
    'email-already-in-use' => _('This email already has an account', 'לאימייל הזה כבר יש חשבון'),
    'weak-password' => _('Password must be at least 6 characters', 'סיסמה של 6 תווים לפחות'),
    'invalid-email' => _('Invalid email', 'אימייל לא תקין'),
    'network-request-failed' => _('No connection', 'אין חיבור'),
    _ => _('Sign-in failed ($code)', 'ההתחברות נכשלה ($code)'),
  };
  String migrated(int n) => _('$n tournaments moved to your account', '$n טורנירים הועברו לחשבון שלך');

  // ---------------------------------------------------------------- online host
  String get joinCodeLabel => _('Join code', 'קוד הצטרפות');
  String get getCode => _('Get code', 'קבל קוד');
  String shareCodeText(String name, String code) =>
      '${_('Join "$name" on Duel Network with code $code', 'הצטרפו ל"$name" ב-Duel Network עם הקוד $code')}\n'
      'https://duel-network.web.app/join/$code';
  String get qrTooltip => _('Show QR code', 'הצגת קוד QR');
  String get qrTitle => _('Scan to join', 'סרקו כדי להצטרף');
  String get qrBody =>
      _('Opens the app if it is installed, otherwise the website', 'פותח את האפליקציה אם היא מותקנת, ואם לא — את האתר');
  String get shareTooltip => _('Share', 'שיתוף');
  String get copyTooltip => _('Copy', 'העתקה');
  String get joinModeLabel => _('Who can join', 'מי יכול להצטרף');
  String get joinOpen => _('Anyone with the code', 'כל מי שיש לו קוד');
  String get joinApproval => _('Only after I approve', 'רק אחרי אישור שלי');
  String get joinClosedOnStart => _('Code closes when the event starts', 'הקוד נסגר כשהטורניר מתחיל');
  String countReported(int rep, int total) => _('Reported $rep/$total', 'דווחו $rep/$total');
  String countPending(int n) => _('$n unconfirmed', '$n ממתינים לאישור');
  String countDisputed(int n) => _(n == 1 ? '1 dispute' : '$n disputes', n == 1 ? 'מחלוקת אחת' : '$n מחלוקות');
  String get draftBanner => _('Draft — players can\'t see this round yet', 'טיוטה — השחקנים עוד לא רואים את הסבב');
  String get sendToPlayers => _('Send to players', 'שלח לשחקנים');
  String get waitingConfirm => _('Waiting for confirmation', 'ממתין לאישור');
  String get disputed => _('Disputed', 'במחלוקת');
  String claimedBy(String name, String score) => _('$name says $score', '$name טוען $score');
  String get chooseResult => _('Choose the result', 'בחר את התוצאה');
  String get otherResult => _('Other result…', 'תוצאה אחרת…');
  String get joinRequests => _('Join requests', 'בקשות הצטרפות');
  String get approve => _('Approve', 'אישור');
  String get addMe => _('Add me as a player', 'הוסף אותי כשחקן');
  String get online => _('Online', 'אונליין');
  String get guest => _('Guest', 'אורח');

  // ---------------------------------------------------------------- online player
  String get joinWithCode => _('Join with code', 'הצטרף עם קוד');
  String get codeHint => _('6-character code from the host', 'קוד של 6 תווים מההוסט');
  String get join => _('Join', 'הצטרף');
  String get badCode => _('No tournament with this code', 'אין טורניר עם הקוד הזה');
  String get joinClosed => _('This tournament is closed for joining', 'הטורניר סגור להצטרפות');
  String get joinRemoved => _('The host removed you from this tournament', 'ההוסט הסיר אותך מהטורניר');
  String get requestSent => _('Request sent — waiting for the host', 'הבקשה נשלחה — ממתינים להוסט');
  String get hosting => _('Hosting', 'מארח');
  String get playing => _('Playing', 'משחק');
  String get myMatch => _('My match', 'המשחק שלי');
  String get youAreIn => _('You\'re in!', 'אתה בפנים!');
  String get waitingHostStart => _('Waiting for the host to start', 'ממתינים שההוסט יתחיל');
  String get requestSentTitle => _('Request sent', 'הבקשה נשלחה');
  String get requestSentBody => _('Waiting for the host to approve', 'ממתינים לאישור ההוסט');
  String get joiningTitle => _('Joining…', 'מצטרף…');
  String get openingTournament => _('Entering the tournament…', 'נכנסים לטורניר…');
  String playersIn(int n) => _(n == 1 ? '1 player in' : '$n players in', n == 1 ? 'שחקן אחד בפנים' : '$n שחקנים בפנים');
  String get live => _('Live', 'חי');
  String get reconnecting => _('Reconnecting…', 'מתחבר מחדש…');
  String joiningWithCode(String code) => _(
    'Joining tournament $code. Sign in once so the host sees your name; it takes a few seconds.',
    'מצטרפים לטורניר $code. מתחברים פעם אחת כדי שההוסט יראה את השם שלכם; זה לוקח כמה שניות.',
  );
  String get offlineBanner => _(
    'No connection. What you see may be out of date; it updates by itself when you\'re back online.',
    'אין חיבור. ייתכן שהמידע לא עדכני; הוא יתעדכן לבד כשהחיבור יחזור.',
  );
  String get loadFailed => _('Couldn\'t open the tournament', 'לא הצלחנו לפתוח את הטורניר');
  String get loadFailedBody => _('Check the connection and try again.', 'בדקו את החיבור ונסו שוב.');
  String get tryAgain => _('Try again', 'לנסות שוב');
  String get standingsAfterRound1 => _('Standings appear after round 1', 'הדירוג יופיע אחרי סיבוב 1');

  /// "You finished 3rd of 6" / shared places: "You finished joint 3rd–4th of 6".
  String youFinished(int from, int to, int of) => from == to
      ? _('You finished ${_ord(from)} of $of', 'סיימת במקום $from מתוך $of')
      : _('You finished joint ${_ord(from)}–${_ord(to)} of $of', 'סיימת במקומות $from–$to מתוך $of');
  static String _ord(int n) {
    final teen = n % 100 >= 11 && n % 100 <= 13;
    final suffix = teen
        ? 'th'
        : switch (n % 10) {
            1 => 'st',
            2 => 'nd',
            3 => 'rd',
            _ => 'th',
          };
    return '$n$suffix';
  }

  String get finalLabel => _('Final', 'סופי');
  String get unconfirmed => _('Unconfirmed', 'לא אושר');
  String pendingReport(String by, String other) =>
      _('Reported by $by · waiting for $other to confirm', 'דווח על ידי $by · ממתין לאישור של $other');
  String get waitingNextRound => _('Waiting for the next round', 'ממתינים לסבב הבא');
  String get reportResult => _('Report result', 'דווח תוצאה');
  String opponentReported(String name, String score) => _('$name reported $score', '$name דיווח $score');
  String get confirmResult => _('Confirm', 'אשר');
  String get disputeResult => _('Dispute', 'ערער');
  String get youReported => _('You reported — waiting for your opponent', 'דיווחת — ממתין ליריב');
  String get disputeSent => _('Disputed — the host will decide', 'במחלוקת — ההוסט יכריע');
  String get dropFromEvent => _('Drop from the tournament', 'פרישה מהטורניר');
  String get dropFromEventBody => _('You won\'t be paired from the next round.', 'לא תשובץ החל מהסבב הבא.');
  String get youDropped => _('You dropped from this tournament', 'פרשת מהטורניר');
  String get notInEventYet => _('Waiting for the host to add you', 'ממתינים שההוסט יוסיף אותך');
  String get tournamentGone => _('The host deleted this tournament', 'ההוסט מחק את הטורניר');

  // ---------------------------------------------------------------- my match status
  /// "my–their" score kept left-to-right inside Hebrew text; without the
  /// isolate the bidi algorithm flips it ("הפסדת 1–2" would show as 2–1).
  String _score(int a, int b) => '\u2066$a–$b\u2069';
  String youWon(int a, int b) => _('You won ${_score(a, b)}', 'ניצחת ${_score(a, b)}');
  String youLost(int a, int b) => _('You lost ${_score(a, b)}', 'הפסדת ${_score(a, b)}');
  String myDraw(int a, int b) => _('Draw ${_score(a, b)}', 'תיקו ${_score(a, b)}');
  String get byeAutoWin => _('Bye — automatic win', 'BYE — ניצחון אוטומטי');
  String get resultFinal => _('Result recorded', 'התוצאה נרשמה');
  String agreedResult(String score) => _('Agreed: $score', 'סוכם: $score');
  String get agreedBody => _(
    'Both of you reported it. The host\'s phone records it in a moment.',
    'שניכם דיווחו אותה תוצאה. הטלפון של ההוסט ירשום אותה עוד רגע.',
  );
  String get confirmedToast => _('Confirmed', 'אושר');
  String get awaitingHost => _('Awaiting the host', 'ממתין לרישום אצל ההוסט');
  String bgTitle(String name) => _('Duel Network is running $name', 'Duel Network מריץ את $name');
  String get bgText => _('Results and joins update in the background', 'תוצאות והצטרפויות מתעדכנות ברקע');
  String get savedOffline => _('Saved. It will be sent when the connection is back.', 'נשמר. יישלח כשהחיבור יחזור.');
  String get notSent => _('Not sent. Check the connection and try again.', 'לא נשלח. בדקו את החיבור ונסו שוב.');
  String get tableCaption => _('TABLE', 'שולחן');
  String waitingFor(String name) => _('Waiting for $name to confirm', 'ממתין לאישור של $name');
  String youReportedScore(String r) => _('You reported: $r', 'דיווחת: $r');
  String get change => _('Change', 'שינוי');
  String opponentReportedTitle(String name) => _('$name reported a result', '$name דיווח תוצאה');
  String get disputeBody => _('The two reports differ. Tell the host.', 'הדיווחים שונים. פנה להוסט.');
  String resultSent(String name) =>
      _('Result sent — $name will be asked to confirm', 'התוצאה נשלחה — $name יתבקש לאשר');
  String get disputeBodyHost => _('The two reports differ. You decide.', 'הדיווחים שונים. ההכרעה שלך.');
  String get resolveDispute => _('Decide the result', 'הכרע תוצאה');
  String get resultRecordedGuest => _(
    'Result recorded — if there is a problem with the report, please contact the host',
    'התוצאה נרשמה - במידה ויש בעיה עם הדיווח נא לפנות למארח',
  );
  String get finishConfirmBody => _('No more rounds will be paired after this.', 'אחרי הסיום לא ישובצו עוד סבבים.');
  String get confirmQuestion => _('Is this the result?', 'זו התוצאה?');
  String get later => _('Later', 'אחר כך');
  String get roundClockHost => _('The host runs the clock', 'ההוסט מפעיל את השעון');

  // ---------------------------------------------------------------- joining / history
  String get joinClosedLate =>
      _('Registration is closed — no more rounds to pair you into', 'ההרשמה נסגרה — אין יותר סבבים לשבץ אותך אליהם');
  String playerJoined(String name) => _('$name joined the tournament', '$name הצטרף לטורניר');
  String joinRequestFrom(String name) => _('$name asks to join — see Players', '$name מבקש להצטרף — ראה שחקנים');
  String get playingNow => _('Playing now', 'משחק עכשיו');
  String get history => _('History', 'היסטוריה');
  String get tournamentOverFinal => _('Tournament over — final standings', 'הטורניר הסתיים — דירוג סופי');

  // ---------------------------------------------------------------- history & stats
  String get stats => _('Stats', 'סטטיסטיקה');
  String get myDecks => _('My decks', 'הדקים שלי');
  String get matchups => _('Matchups', 'מאצ\'אפים');
  String get allMyDecks => _('All my decks', 'כל הדקים שלי');
  String get deck => _('Deck', 'דק');
  String get opponentDeck => _('Opponent deck', 'דק יריב');
  String get unmarked => _('Not recorded', 'לא סומן');
  String get whichDeck => _('Which deck did you play?', 'איזה דק שיחקת?');
  String get myDeckHint => _('e.g. Xros Heart', 'למשל Xros Heart');
  String get oppDeckHint => _('Opponent\'s deck', 'הדק של היריב');
  String get myRounds => _('My rounds', 'הסיבובים שלי');
  String get noStatsYet => _('No finished tournaments yet', 'עוד אין טורנירים שהסתיימו');
  String get noStatsBody => _(
    'Play a tournament, then open it from History and record the decks.',
    'שחק טורניר, ואז פתח אותו מההיסטוריה וסמן את הדקים.',
  );
  String get tournamentsShort => _('Events', 'טורנירים');
  String get wld => _('W-L-D', 'נ-ה-ת');
  String get winRate => _('Win %', 'ניצחון %');
  String get myRecord => _('My record', 'התיעוד שלי');

  // ---------------------------------------------------------------- open-first flow
  String get openAndGetCode => _('Open tournament and get a code', 'פתח טורניר וקבל קוד');
  String get setupGuideTitle => _('While players join', 'בזמן שהשחקנים מצטרפים');
  String get setupGuide1 =>
      _('Share the code at the top — players join from their phones', 'שתף את הקוד למעלה — שחקנים מצטרפים מהטלפון');
  String get setupGuide2 =>
      _('Players without the app: add them by name here', 'שחקנים בלי האפליקציה: הוסף אותם כאן בשם');
  String get setupGuide3 =>
      _('Rounds, time and top cut: the ⚙ button at the top', 'סיבובים, זמן וטופ קאט: כפתור ⚙ למעלה');

  // ---------------------------------------------------------------- who reported
  String get byHost => _('Recorded by the host', 'נרשם על ידי ההוסט');
  String get byDispute => _('Disputed — decided by the host', 'במחלוקת — הוכרע על ידי ההוסט');
  String get byYouVsGuest => _('Reported by you (opponent without the app)', 'דווח על ידך (יריב בלי האפליקציה)');
  String byPlayer(String n) => _('Reported by $n', 'דווח על ידי $n');
  String byYouAcceptedBy(String n) => _('Reported by you, accepted by $n', 'דווח על ידך, אושר על ידי $n');
  String byThemAcceptedByYou(String n) => _('Reported by $n, accepted by you', 'דווח על ידי $n, אושר על ידך');
  String byAccepted(String a, String b) => _('Reported by $a, accepted by $b', 'דווח על ידי $a, אושר על ידי $b');

  // ---------------------------------------------------------------- player time notices
  String get overtimeNotice =>
      _('Overtime — finish your turns, then report the result', 'תורות נוספים — סיימו את התורות ודווחו תוצאה');
  String get timeUpNotice => _('Time is up — report your result now', 'הזמן נגמר — דווחו את התוצאה עכשיו');

  // ---------------------------------------------------------------- join card
  String get joinTournament => _('Join a tournament', 'הצטרפות לטורניר');
  String get joinTournamentBody => _('Enter the 6-character code from the host', 'הקלד את הקוד בן 6 התווים מההוסט');

  // ---------------------------------------------------------------- memory gauge win button
  String get winShort => _('Win', 'ניצחון');

  // ---------------------------------------------------------------- results / accepting / back a round
  String get sendResults => _('Send results to players', 'שלח תוצאות לשחקנים');
  String get sendResultsHint => _('Players see final standings and prizes', 'השחקנים יראו דירוג סופי ופרסים');
  String get finalResults => _('Results', 'תוצאות');
  String get waitingFinalResults =>
      _('Tournament over — waiting for the final results', 'הטורניר הסתיים — ממתינים לתוצאות הסופיות');
  String nextAcceptingPending(int n) => _(
    n == 1 ? 'Continue · accept 1 report' : 'Continue · accept $n reports',
    n == 1 ? 'המשך · קבל דיווח 1' : 'המשך · קבל $n דיווחים',
  );
  String get acceptPendingHint => _('Unconfirmed reports count as reported', 'דיווחים שלא אושרו ייחשבו כמדווחים');
  String acceptPendingTitle(int n) => _('Accept $n unconfirmed reports?', 'לקבל $n דיווחים שלא אושרו?');
  String get acceptPendingBody => _(
    'The reported results become final; the opponents can no longer confirm or dispute them.',
    'התוצאות שדווחו יהפכו לסופיות, והיריבים כבר לא יוכלו לאשר או לערער עליהן.',
  );
  String get backOneRound => _('Back one round', 'חזרה סיבוב אחד אחורה');
  String backOneRoundTitle(String round) => _('Delete $round?', 'למחוק את $round?');
  String get backOneRoundBody => _(
    'This round and its results are deleted; the round before becomes current so you can fix it and pair again.',
    'הסיבוב והתוצאות שלו יימחקו; הסיבוב הקודם יחזור להיות הנוכחי, כדי שתוכל לתקן אותו ולשבץ שוב.',
  );
  String get byYouUnconfirmed => _('Reported by you (accepted without confirmation)', 'דווח על ידך (התקבל בלי אישור)');
  String byUnconfirmed(String n) =>
      _('Reported by $n (accepted without confirmation)', 'דווח על ידי $n (התקבל בלי אישור)');

  // ---------------------------------------------------------------- manual pairing
  String get swapHint => _('Tap two players to swap them', 'הקש על שני שחקנים כדי להחליף ביניהם');
  String swapPickSecond(String name) => _('Now tap who swaps with $name', 'עכשיו הקש על מי שיתחלף עם $name');

  // ---------------------------------------------------------------- review fixes
  String get joinAlreadyDropped => _('You dropped from this tournament', 'פרשת מהטורניר הזה');

  // ---------------------------------------------------------------- Aviv's list (1.7)
  String get elimination => _('Elimination', 'אלימינציה');
  String get elimExplain => _(
    'Single elimination: lose once and you are out. Seeds are drawn at random; with an odd field the top seeds get a bye.',
    'נוקאאוט: מי שמפסיד פעם אחת יוצא. הדירוג נקבע בהגרלה, וכשמספר השחקנים לא עגול — המדורגים ראשונים מקבלים BYE.',
  );
  String formatName(int i) => [swiss, roundRobin, elimination][i];

  String get scoring => _('Scoring', 'ניקוד');
  String get winPointsLabel => _('Points for a win', 'נקודות לניצחון');
  String get drawPointsLabel => _('Points for a draw', 'נקודות לתיקו');
  String get tiebreakersLabel => _('Tiebreakers', 'שוברי שוויון');
  String get tiebreakersHint =>
      _('When points are equal, in this order. Last: a random draw.', 'כשהנקודות שוות, לפי הסדר הזה. אחרון: הגרלה.');
  String tbName(String tb) => switch (tb) {
    'omw' => _('Opponents\' match-win % (OMW)', 'אחוז ניצחונות של היריבים (OMW)'),
    'oomw' => _('Opponents\' opponents\' match-win % (OOMW)', 'אחוז ניצחונות של יריבי היריבים (OOMW)'),
    'gwp' => _('Own game-win % (GW)', 'אחוז משחקונים שניצחתי (GW)'),
    'ogw' => _('Opponents\' game-win % (OGW)', 'אחוז משחקונים של היריבים (OGW)'),
    _ => tb,
  };
  String get tbOff => _('Not used', 'לא בשימוש');
  String get advanced => _('Advanced', 'מתקדם');
  String get bandaiDefault => _('Bandai default', 'ברירת המחדל של בנדאי');

  String lateTitle(String names) => _('Late entry: $names', 'נוסף באיחור: $names');
  String lateMissed(int n) => _(
    n == 1 ? 'Missed 1 round. It counts as:' : 'Missed $n rounds. They count as:',
    n == 1 ? 'פספס סיבוב אחד. הוא נחשב:' : 'פספס $n סיבובים. הם נחשבים:',
  );
  String get lateAsNone => _('Nothing — 0 points, no record', 'כלום — 0 נקודות, בלי רישום');
  String get lateAsLoss => _('Losses', 'הפסדים');
  String get lateAsWin => _('Wins', 'ניצחונות');
  String lateVsBye(String name) => _('Play $name now (instead of their bye)', 'לשחק עכשיו נגד $name (במקום ה-BYE שלו)');
  String get lateVsByeBody =>
      _('This round becomes a real match for both of them.', 'הסיבוב הזה הופך למשחק אמיתי לשניהם.');
  String get lateEntryMenu => _('Late entry…', 'כניסה באיחור…');

  String get callPlayer => _('Call player…', 'קריאה לשחקן…');
  String get callDeck => _('Deck check', 'בדיקת חפיסה');
  String get callJudge => _('See the judge after the match', 'לגשת לשופט בסוף המשחק');
  String get callClear => _('Cancel the call', 'ביטול הקריאה');
  String callName(String c) => c == 'deck' ? callDeck : callJudge;
  String get calledTitle => _('The organiser is calling you', 'המארגן קורא לך');
  String calledBody(String c) => c == 'deck'
      ? _('Bring your deck to the judge for a deck check.', 'גשו עם החפיסה לשופט לבדיקת חפיסה.')
      : _('Go to the judge when your match ends.', 'גשו לשופט כשהמשחק שלכם נגמר.');

  String get playersShareQrLabel => _('Players can show the join QR', 'שחקנים יכולים להציג QR להצטרפות');
  String get playersShareQrBody => _('Off: only you show the code', 'כבוי: רק אתה מציג את הקוד');

  String get lifeCounter => _('Life counter', 'מונה חיים');
  String get lifeCounterBody => _('Two players, with a calculator', 'שני שחקנים, עם מחשבון');
  String get startingLife => _('Starting life', 'חיים בהתחלה');
  String get resetLife => _('Reset', 'איפוס');
  String get lifeAmount => _('Amount', 'כמות');
  String get lifeHistory => _('History', 'היסטוריה');

  // ---------------------------------------------------------------- looks (1.8)
  String get lookTitle => _('Look', 'מראה');
  String get lookArena => _('Arena', 'זירה');
  String get lookArenaBody => _('Calm and sharp. Default', 'שקט וחד. ברירת המחדל');
  String get lookNeon => _('Neon network', 'רשת ניאון');
  String get lookNeonBody => _('Glowing lines on a night network', 'קווים זוהרים על רשת לילית');
  String get lookClassic => _('Classic', 'קלאסי');
  String get lookClassicBody => _('The look before 1.8', 'המראה שלפני 1.8');

  // ---------------------------------------------------------------- 1.9
  String get colWin => _('Win', 'נצ׳');
  String get winLegend => _('Win = share of games won.', 'נצ׳ = אחוז המשחקונים שניצח.');
  String sentAt(String when) => _('Sent to players $when', 'נשלח לשחקנים $when');
  String pairedAt(String when) => _('Paired $when', 'הוגרל $when');
  String get setClock => _('Set the clock', 'כיוון השעון');
  String clockWillShow(String time) => _('The clock will show $time', 'השעון יציג $time');
  String clockInvalid(int max) => _('Seconds 0–59, minutes up to $max', 'שניות 0–59, דקות עד $max');
  String get setClockBody => _('Time left in the round', 'הזמן שנותר בסבב');
  String get minutesShort => _('min', 'דק׳');
  String get secondsShort => _('sec', 'שנ׳');
  String get scanQr => _('Scan QR', 'סריקת QR');
  String get scanToJoin => _("Scan the host's QR", 'סריקת ה-QR של המארגן');
  String get orTypeCode => _('or type the 6-character code', 'או הקלידו את הקוד בן 6 התווים');
  String get scanQrTitle => _('Scan the tournament QR', 'סריקת ה-QR של הטורניר');
  String get scanQrHint => _("Point the camera at the QR on the host's phone", 'כוונו את המצלמה ל-QR בטלפון של המארגן');
  String get scanNoCamera => _(
    'No camera access. Allow the camera in the phone settings, or type the code.',
    'אין גישה למצלמה. אפשר לאשר מצלמה בהגדרות הטלפון, או להקליד את הקוד.',
  );
  String get scanNotOurs => _('That QR is not a Duel Network tournament', 'ה-QR הזה הוא לא של טורניר Duel Network');
}
