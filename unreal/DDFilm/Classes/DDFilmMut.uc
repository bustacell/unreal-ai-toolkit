//=============================================================================
// DDFilmMut - bot film, the match side (tools\mapgen\Film-Map.ps1, skill bot-film).
//
//   DmDeck16?Game=UnrealShare.DeathMatchGame?Mutator=DDFilm.DDFilmMut
//   NyLeve?Game=DDFilm.DDQuestGame?Mutator=DDFilm.DDFilmMut                      (a level of the campaign: bots vs monsters)
//   ?FilmTime=<game seconds> ?FilmBots=<n> ?FilmSkill=<0..3, 3 = Unreal> ?FilmPov=<0..1 share of first-person shots>
//   ?FilmSettle=<seconds before the first cut> ?FilmSpeed=<0.1..1, the whole game slower>
// Sets the number and skill of the bots and adds DDFilmRules (camera class, kill log). Every tick it drives the
// director (DDFilmSpectator): a spectator's own PlayerTick belongs to its state.
//=============================================================================
class DDFilmMut extends Mutator;

var bool bReady;
var DDFilmSpectator Cam;
var DDFilmRules Rules;

static function string OptionOf(string URL, string Key, string Def)
{
	local int i;
	local string S;

	i = InStr(Caps(URL), "?" $ Caps(Key) $ "=");
	if (i < 0)
		return Def;
	S = Mid(URL, i + Len(Key) + 2);
	i = InStr(S, "?");
	if (i >= 0)
		S = Left(S, i);
	return S;
}

// before anybody logs in: the rules must already be there to make the human the camera
function PostBeginPlay()
{
	Super.PostBeginPlay();
	Rules = Spawn(class'DDFilmRules');
	Rules.Mut = self;
	Rules.AddSelfToGame();
}

// the first tick sets the match up: after the game read its ini values, before its first timer adds bots
function Tick(float Delta)
{
	local DeathMatchGame G;
	local string URL;

	if (bReady)
	{
		if (Cam != None)
			Cam.FilmTick();
		return;
	}
	bReady = true;
	G = DeathMatchGame(Level.Game);
	if (G == None)
	{
		Log("ForgeFilm: this game type has no bots (" $ Level.Game.Class $ ")");
		return;
	}
	URL = Level.GetLocalURL();
	G.RemainingBots = Clamp(int(OptionOf(URL, "FilmBots", "6")), 1, 16);
	if (G.BotConfig != None)
	{
		G.BotConfig.bAdjustSkill = false;
		G.BotConfig.bRandomOrder = true;        // other faces in every take
		G.BotConfig.Difficulty = Clamp(int(OptionOf(URL, "FilmSkill", "3")), 0, 3);
	}
	Log("ForgeFilm: " $ G.RemainingBots $ " bots, game " $ G.Class);
}

defaultproperties
{
}
