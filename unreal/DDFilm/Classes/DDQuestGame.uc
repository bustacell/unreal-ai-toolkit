//=============================================================================
// DDQuestGame - a level of the campaign played by bots: one team of bots, the level's monsters stay in.
// Unreal's bots hate every pawn that is not a teammate, and the monsters attack every player, bots included. Left
// alone the bots only roam for items and may never meet a monster, so every two seconds a bot without a fight is
// sent after the nearest hostile monster it can find a path to (it then hunts it along the level's paths).
// Peaceful creatures (Nali, cows, birds, fish) are left alone: see DDFilmRules.ModifyThreat.
// Used by Film-Map.ps1 for every map that is not a deathmatch map.
//=============================================================================
class DDQuestGame extends TeamGame;

var int Beat;
var string Arsenal[6];
var Bots Seen[16];
var vector SeenAt[16];
var float SeenSince[16];

event InitGame(string Options, out string Error)
{
	Super.InitGame(Options, Error);
	bNoMonsters = false;
	MaxTeams = 1;
	bSpawnInTeamArea = false;
	FriendlyFireScale = 0;
	GoalTeamScore = 0;
}

static function bool Hostile(Pawn P)
{
	local ScriptedPawn S;

	S = ScriptedPawn(P);
	return S != None && !S.bDeleteMe && S.Health > 0 && !S.IsInState('Dying') && !class'DDFilmRules'.static.Peaceful(S);
}

// the nearest hostile monster that B can reach along the paths (or straight)
function Pawn Quarry(Bots B)
{
	local Pawn P, Best;
	local float D, BestD;

	BestD = 1000000;
	for (P = Level.PawnList; P != None; P = P.NextPawn)
	{
		if (!Hostile(P))
			continue;
		D = VSize(P.Location - B.Location);
		if (D >= BestD)
			continue;
		if (!B.ActorReachable(P) && B.FindPathToward(P) == None)
			continue;
		BestD = D;
		Best = P;
	}
	return Best;
}

// Where a bot appears (and comes back after a death): a path node near a group of hostile monsters, not too close to
// any of them, never in water or a pain zone. A level's start is often a room whose doors only the player's progress
// opens (triggers, keys, scripted events), so bots that start there may never meet a monster.
function NavigationPoint FindPlayerStart(byte Team, optional string incomingName)
{
	local NavigationPoint N, Best;
	local Pawn P;
	local float D, S, BestS;
	local int Near;
	local bool bClose;

	BestS = 0;
	for (N = Level.NavigationPointList; N != None; N = N.NextNavigationPoint)
	{
		if (!N.IsA('PathNode') && !N.IsA('InventorySpot') && !N.IsA('PlayerStart'))
			continue;
		if (N.Region.Zone == None || N.Region.Zone.bWaterZone || N.Region.Zone.bPainZone)
			continue;
		Near = 0;
		bClose = false;
		for (P = Level.PawnList; P != None && !bClose; P = P.NextPawn)
		{
			if (P.bIsPlayer && !P.IsA('PlayerPawn') && P.Health > 0 && VSize(P.Location - N.Location) < 80)
				bClose = true;                                   // somebody stands there already
			if (!Hostile(P))
				continue;
			D = VSize(P.Location - N.Location);
			if (D < 750)
				bClose = true;
			else if (D < 2200)
				Near++;
		}
		if (bClose || Near == 0)
			continue;
		S = Min(Near, 6) + 2.5 * FRand();
		if (S > BestS)
		{
			BestS = S;
			Best = N;
		}
	}
	if (Best != None)
		return Best;
	return Super.FindPlayerStart(Team, incomingName);
}

// A bot that has not moved for 8 s and sees no enemy is stuck (mostly: hunting a monster behind a door that only the
// player's progress opens). Unless the camera is on it, it drops in again somewhere else, near other monsters.
function bool Unstuck(Bots B)
{
	local int i, Free;
	local DDFilmSpectator Cam;
	local NavigationPoint N;

	Free = -1;
	for (i = 0; i < ArrayCount(Seen); i++)
	{
		if (Seen[i] == B)
			break;
		if (Free < 0 && (Seen[i] == None || Seen[i].bDeleteMe))
			Free = i;
	}
	if (i == ArrayCount(Seen))
	{
		if (Free < 0)
			return false;
		i = Free;
		Seen[i] = B;
		SeenAt[i] = B.Location;
		SeenSince[i] = Level.TimeSeconds;
		return false;
	}
	if (VSize(B.Location - SeenAt[i]) > 150 || (B.Enemy != None && B.LineOfSightTo(B.Enemy)))
	{
		SeenAt[i] = B.Location;
		SeenSince[i] = Level.TimeSeconds;
		return false;
	}
	if (Level.TimeSeconds - SeenSince[i] < 8)
		return false;
	foreach AllActors(class'DDFilmSpectator', Cam)
		if (Cam.Cur == B)
			return false;
	N = FindPlayerStart(0);
	if (N == None || !B.SetLocation(N.Location))
		return false;
	Log("ForgeFilm unstuck " $ Level.TimeSeconds $ " " $ B.PlayerReplicationInfo.PlayerName);
	B.Enemy = None;
	B.Velocity = vect(0, 0, 0);
	B.Acceleration = vect(0, 0, 0);
	SeenAt[i] = B.Location;
	SeenSince[i] = Level.TimeSeconds;
	return true;
}

function Rally()
{
	local Pawn P, M;
	local Bots B;

	for (P = Level.PawnList; P != None; P = P.NextPawn)
	{
		B = Bots(P);
		if (B == None || B.Health <= 0 || B.IsInState('Dying'))
			continue;
		Unstuck(B);
		// busy with a fight: let it be. Roaming, wandering or a hunt that went nowhere: send it on.
		if (B.Enemy != None && B.Enemy.Health > 0 && !B.Enemy.bDeleteMe
			&& (B.IsInState('Attacking') || B.IsInState('TacticalMove') || B.IsInState('Charging')
			|| B.IsInState('RangedAttack') || B.IsInState('Hunting') || B.IsInState('TakeHit')
			|| B.IsInState('FallingState') || B.IsInState('Retreating')))
			continue;
		M = Quarry(B);
		if (M == None || !B.SetEnemy(M))
			continue;
		B.LastSeenPos = M.Location;
		B.LastSeeingPos = vect(1000000, 0, 0);
		B.GotoState('Hunting');
		Log("ForgeFilm hunt " $ Level.TimeSeconds $ " " $ B.PlayerReplicationInfo.PlayerName $ " > " $ M.MenuName $ " "
			$ int(VSize(M.Location - B.Location)));
	}
}

// every bot spawns with one real weapon besides the pistol, full of ammo: with the Dispersion Pistol alone the first
// Krall Elite ends the expedition
function AddDefaultInventory(Pawn P)
{
	local class<Weapon> C;
	local Weapon W;

	Super.AddDefaultInventory(P);
	if (Bots(P) == None)
		return;
	C = class<Weapon>(DynamicLoadObject(Arsenal[Rand(ArrayCount(Arsenal))], class'Class', true));
	if (C == None || P.FindInventoryType(C) != None)
		return;
	W = Spawn(C,,, P.Location);
	if (W == None)
		return;
	W.LifeSpan = W.Default.LifeSpan;
	W.Instigator = P;
	W.BecomeItem();
	P.AddInventory(W);
	W.GiveAmmo(P);
	if (W.AmmoType != None)
		W.AmmoType.AmmoAmount = W.AmmoType.MaxAmmo;
	W.SetSwitchPriority(P);
	W.WeaponSet(P);
	P.SwitchToBestWeapon();
}

function Timer()
{
	Super.Timer();
	Beat++;
	if (Beat % 2 == 0)
		Rally();
}

defaultproperties
{
	bNoMonsters=False
	MaxTeams=1
	bSpawnInTeamArea=False
	FriendlyFireScale=0.000000
	GoalTeamScore=0.000000
	GameName="Bot Expedition"
	Arsenal(0)="UnrealShare.ASMD"
	Arsenal(1)="UnrealShare.Eightball"
	Arsenal(2)="UnrealShare.Stinger"
	Arsenal(3)="UnrealI.FlakCannon"
	Arsenal(4)="UnrealI.Minigun"
	Arsenal(5)="UnrealI.RazorJack"
}
