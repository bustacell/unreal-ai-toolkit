//=============================================================================
// DDFilmRules - bot film, the rules side (spawned by DDFilmMut, Unreal 227 game rules).
//   - the one human joins as the film's camera (DDFilmSpectator), so no ?Class= in the URL and User.ini stays as it is
//   - every kill goes to the log on the director's clock, monsters included:
//       ForgeFilm kill <seconds since rolling> <killer|victim|off> <killer name> > <victim name>
//     killer / victim: the one on camera made the kill / died; off: away from the camera. Suicides, falls and team
//     kills are left out. The line format is shared with the other UT toolkits, so film_pick.py reads them all.
//=============================================================================
class DDFilmRules extends GameRules;

var DDFilmMut Mut;

function ModifyPlayerSpawnClass(string Options, out class<PlayerPawn> AClass)
{
	AClass = class'DDFilmSpectator';
}

// bots leave peaceful creatures alone (Nali, cows, birds, fish): Unreal's bots hate everything that is not a teammate
function ModifyThreat(Pawn Other, Pawn Hated, out Pawn.EAttitude Attitude)
{
	if (Other != None && Other.IsA('Bots') && ScriptedPawn(Hated) != None && Peaceful(Hated))
		Attitude = ATTITUDE_Ignore;
}

// by kind as well: a frightened Nali's attitude changes (to fear), and then the attitude alone no longer tells
static function bool Peaceful(Pawn P)
{
	return P.bIsAmbientCreature || P.IsA('Nali') || P.IsA('Cow') || P.IsA('NaliRabbit')
		|| (ScriptedPawn(P) != None && ScriptedPawn(P).AttitudeToPlayer >= ATTITUDE_Ignore);
}

static function string NameOf(Pawn P)
{
	if (P.PlayerReplicationInfo != None && P.PlayerReplicationInfo.PlayerName != "")
		return P.PlayerReplicationInfo.PlayerName;
	if (P.MenuName != "")
		return P.MenuName;
	return string(P.Class.Name);
}

function NotifyKilled(Pawn Killed, Pawn Killer, name DamageType)
{
	local DDFilmSpectator Cam;
	local string Who;

	if (Mut == None || Mut.Cam == None)
		return;
	Cam = Mut.Cam;
	if (Cam.FilmStart <= 0 || Killed == None || Killer == None || Killer == Killed || Killer.bDeleteMe)
		return;
	if (Level.Game.bTeamGame && Killer.PlayerReplicationInfo != None && Killed.PlayerReplicationInfo != None
		&& Killer.PlayerReplicationInfo.Team == Killed.PlayerReplicationInfo.Team)
		return;
	if (Killed.IsA('ScriptedPawn') && Killer.IsA('ScriptedPawn') && Killed.Class == Killer.Class)
		return;
	Who = "off";
	if (Killer == Cam.Cur && Cam.DeadAt == 0)
	{
		Who = "killer";
		Cam.KillAt = Level.TimeSeconds;
	}
	else if (Killed == Cam.Cur && Cam.DeadAt == 0)
		Who = "victim";
	Log("ForgeFilm kill " $ (Level.TimeSeconds - Cam.FilmStart) $ " " $ Who $ " " $ NameOf(Killer) $ " > " $ NameOf(Killed));
}

defaultproperties
{
	bNotifyLogin=True
	bHandleDeaths=True
	bModifyAI=True
}
