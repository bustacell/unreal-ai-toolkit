//=============================================================================
// DDFilmSpectator - bot film, the camera side: a director that follows the fighting and cuts to whoever is in it.
// DDFilmRules makes the human join as this class; DDFilmMut drives it (see there for the URL options).
// In a level of the campaign (DDQuestGame) the monsters that are fighting can be followed too.
//
// Shot types (every cut: "ForgeFilm cut <seconds> <name> <type>"):
//   pov    through the bot's eyes with its weapon in view, the turns a little softened (bots only)
//   chase  behind and above; comes closer when a wall is in the way
//   drone  a free spot around the one followed, gliding after it, framed together with its enemy
//   fixed  a TV camera above one of the map's path nodes that sees the action, panning and zooming after it
// So every map works as it is: no camera actors needed.
// The camera is computed in PlayerCalcView, once per drawn frame. UnrealScript has no exponent literals (1e9 is 1).
//=============================================================================
class DDFilmSpectator extends UnrealSpectator;

const S_POV = 0;
const S_CHASE = 1;
const S_DRONE = 2;
const S_FIXED = 3;

var DDFilmMut Mut;
var float FilmTime, Settle, PovShare, GameRate;
var float FilmStart, ShotStart, ShotLen, CutAt, DeadAt, KillAt, LostAt, NextThink, LastCalc, EndAt;
var Pawn Cur;
var int Shot;
var vector CamPos, LastLoc, Goal;
var rotator CamRot;
var float CamFOV, ChaseDist, SpotAge;
var int RefYaw, CamAng;
var bool bSnap, bQuit;
var Weapon HandSet;

event PostBeginPlay()
{
	local string URL;

	Super.PostBeginPlay();
	HUDType = class'DDFilmHUD';
	foreach AllActors(class'DDFilmMut', Mut)
		break;
	if (Mut != None)
		Mut.Cam = self;
	URL = Level.GetLocalURL();
	FilmTime = float(class'DDFilmMut'.static.OptionOf(URL, "FilmTime", "120"));
	Settle = float(class'DDFilmMut'.static.OptionOf(URL, "FilmSettle", "6"));
	PovShare = float(class'DDFilmMut'.static.OptionOf(URL, "FilmPov", "0.45"));
	GameRate = FClamp(float(class'DDFilmMut'.static.OptionOf(URL, "FilmSpeed", "1")), 0.1, 1);
	SetCollision(false, false, false);
	bCollideWorld = false;
	bHidden = true;
	CamFOV = 90;
}

// nobody steers this spectator; Esc ends the take
exec function Fire(optional float F) {}
exec function AltFire(optional float F) {}
exec function Jump(optional float F) {}
exec function ShowMenu() { Finish("stopped with Esc"); }

function Finish(string Why)
{
	if (bQuit)
		return;
	bQuit = true;
	Log("ForgeFilm: " $ Why);
	ConsoleCommand("exit");
}

static function int Signed(int A)
{
	A = A & 65535;
	if (A > 32767)
		A -= 65536;
	return A;
}

// R moved towards T by the share A of the way, always the short way round
static function rotator Ease(rotator R, rotator T, float A)
{
	A = FMin(1.0, A);
	R.Yaw += int(Signed(T.Yaw - R.Yaw) * A);
	R.Pitch = Signed(R.Pitch) + int(Signed(T.Pitch - R.Pitch) * A);
	R.Roll = 0;
	return R;
}

function bool Alive(Pawn P)
{
	return P != None && !P.bDeleteMe && P.Health > 0 && !P.bHidden && !P.IsInState('Dying');
}

// where a pawn looks: bots keep a view rotation, monsters only face their way
function rotator ViewOf(Pawn P)
{
	if (P.bIsPlayer)
		return P.ViewRotation;
	return P.Rotation;
}

function bool Followable(Pawn P)
{
	if (P == self || !Alive(P) || P.IsA('PlayerPawn'))
		return false;
	if (P.IsA('Bots'))
		return P.PlayerReplicationInfo != None;
	return P.IsA('ScriptedPawn') && Foe(P) != None && Foe(P).bIsPlayer;   // a monster only while it fights a bot
}

// an enemy that this pawn sees right now
function Pawn Foe(Pawn P)
{
	if (P == None || !Alive(P.Enemy) || P.Enemy == self || P.Enemy.IsA('PlayerPawn') || !P.LineOfSightTo(P.Enemy))
		return None;
	return P.Enemy;
}

// how worth watching a pawn is right now
function float Score(Pawn P)
{
	local float S;
	local Pawn E;

	S = FRand();
	E = Foe(P);
	if (E != None)
	{
		S += 5;
		if (VSize(E.Location - P.Location) < 1200)
			S += 1;
		S += 2 * FMin(1, P.Health / FMax(P.Default.Health, 1));   // rather the one who is likely to win the fight
	}
	if (P.bFire != 0 || P.bAltFire != 0)
		S += 3;
	if (!P.bIsPlayer)
		S -= 1.5;                                              // the bots are the heroes; monsters now and then
	if (P == Cur)
		S -= 2.5;
	return S;
}

// called by DDFilmMut every tick
function FilmTick()
{
	local float T;

	T = Level.TimeSeconds;
	bShowScores = false;
	bBehindView = false;
	if (myHUD != None && !myHUD.IsA('DDFilmHUD'))
	{
		myHUD.Destroy();
		myHUD = Spawn(class'DDFilmHUD', self);
	}
	if (GameRate < 1)
	{
		if (EndAt == 0)
			EndAt = Level.TimeDilation * GameRate;
		Level.TimeDilation = EndAt;
	}
	if (T < NextThink)
		return;
	NextThink = T + 0.1;
	Direct(T);
}

function Direct(float T)
{
	local Pawn P, Best;
	local float S, BestS;
	local bool bHold;

	if (FilmStart == 0)
	{
		if (T < Settle)
			return;
	}
	else if (T - FilmStart > FilmTime)
	{
		Finish("cut at end");
		return;
	}
	if (Cur != None && FilmStart > 0)
	{
		if (DeadAt == 0 && !Alive(Cur))
			DeadAt = T;
		if (DeadAt > 0)
			bHold = T - DeadAt < 1.3;                       // stay on the body for a moment
		else
		{
			bHold = T - ShotStart < ShotLen;
			if (Shot == S_FIXED || Shot == S_DRONE)        // lost sight of it for 0.7 s: cut away
			{
				if (FastTrace(Cur.Location, CamPos))
					LostAt = 0;
				else if (LostAt == 0)
					LostAt = T;
				else if (T - LostAt > 0.7)
					bHold = false;
			}
			if (KillAt > 0 && T - KillAt < 1.0)            // never cut away right after a kill
				bHold = true;
			if (!Cur.bIsPlayer && Foe(Cur) == None && T - ShotStart > 1.5)
				bHold = false;                              // the monster's fight is over
		}
		if (bHold)
			return;
	}
	BestS = -1000;
	for (P = Level.PawnList; P != None; P = P.NextPawn)
	{
		if (!Followable(P))
			continue;
		if (P == Cur && DeadAt > 0)
			continue;                                       // respawned already: show somebody else
		S = Score(P);
		if (S > BestS)
		{
			BestS = S;
			Best = P;
		}
	}
	if (Best == None)
		return;
	if (FilmStart == 0)
	{
		FilmStart = T;
		Log("ForgeFilm: rolling for " $ FilmTime $ " s");
		Log("ForgeFilm rate " $ Level.TimeDilation);
	}
	// the same one is still the best: let the shot run on, but not for ever, and not when it was lost
	if (Best == Cur && DeadAt == 0 && LostAt == 0 && T - CutAt < 11)
	{
		ShotStart = T;
		ShotLen = 2;
		return;
	}
	CutTo(Best, T);
}

function CutTo(Pawn P, float T)
{
	local float R;
	local vector Spot, Back;
	local bool bRoom;
	local string Kind;

	Cur = P;
	RefYaw = ViewOf(P).Yaw;
	Back = vector(ViewOf(P));
	Back.Z = 0;
	bRoom = FastTrace(P.Location - Normal(Back) * (190 + P.CollisionRadius) + vect(0, 0, 50), P.Location + vect(0, 0, 40));
	R = FRand();
	if (R < 0.22 && FixedSpot(P, Spot))
	{
		Shot = S_FIXED;
		CamPos = Spot;
		Kind = "fixed";
	}
	else if (P.bIsPlayer && Foe(P) != None && FRand() < PovShare)    // through its eyes only in a fight: else a wall
	{
		Shot = S_POV;
		Kind = "pov";
	}
	else if (bRoom && FRand() < 0.6)
	{
		Shot = S_CHASE;
		Kind = "chase";
	}
	else
	{
		Shot = S_DRONE;
		CamAng = 32768;
		Goal = DroneSpot(P);
		CamPos = Goal;
		SpotAge = 0;
		Kind = "drone";
	}
	bSnap = true;
	HandSet = None;
	ShotStart = T;
	CutAt = T;
	ShotLen = 3.5 + 3.0 * FRand();
	DeadAt = 0;
	KillAt = 0;
	LostAt = 0;
	LastLoc = P.Location;
	Log("ForgeFilm cut " $ (T - FilmStart) $ " " $ class'DDFilmRules'.static.NameOf(P) $ " " $ Kind);
}

// a TV camera position: above a path node that sees the pawn now and where it runs to, some 550 units away (dark
// campaign levels: farther away a fighter is only a shadow)
function bool FixedSpot(Pawn P, out vector Spot)
{
	local NavigationPoint N;
	local vector C, Up, HitN, Ahead;
	local float D, S, BestS;

	Ahead = P.Velocity;
	Ahead.Z = 0;
	Ahead = P.Location + Ahead * 0.8;
	BestS = 1000000;
	for (N = Level.NavigationPointList; N != None; N = N.NextNavigationPoint)
	{
		D = VSize(N.Location - P.Location);
		if (D < 300 || D > 1000 || N.Location.Z < P.Location.Z - 250)
			continue;
		S = Abs(D - 550) + 250 * FRand();
		if (S >= BestS)
			continue;
		C = N.Location + vect(0, 0, 190);
		if (Trace(Up, HitN, C, N.Location, false) != None)
			C = Up - vect(0, 0, 45);
		if (C.Z < N.Location.Z + 40 || !FastTrace(P.Location, C) || !FastTrace(Ahead, C))
			continue;
		BestS = S;
		Spot = C;
	}
	return BestS < 1000000;
}

// the best spot around P: 12 directions x 3 distances. A spot counts only when the whole view cone to it is clear
// (centre, both sides, above) with some room behind the camera. Better: far, behind it, the same side as before.
// Big monsters (a Titan) push the camera out by their size.
function vector DroneSpot(Pawn P)
{
	local int i, j, A, BestA;
	local float Dist, S, BestS, Big;
	local vector Dir, Side, C, Eye, Best;
	local rotator R;

	Big = FMax(0, P.CollisionRadius - 17) * 2.5;
	Eye = P.Location + vect(0, 0, 25);
	BestS = -1000;
	for (j = 0; j < 3; j++)
	{
		Dist = 270 - 65 * j + Big;
		for (i = 0; i < 12; i++)
		{
			A = i * 5461;
			R.Yaw = RefYaw + A;
			Dir = vector(R);
			Side = Dir cross vect(0, 0, 1);
			C = Eye + Dir * Dist + vect(0, 0, 55);
			if (!FastTrace(C, Eye) || !FastTrace(C, Eye + Side * 55) || !FastTrace(C, Eye - Side * 55)
				|| !FastTrace(C, Eye + vect(0, 0, 60)) || !FastTrace(C + Dir * 35, C))
				continue;
			S = Dist / 100 - 1.5 * Cos(A * 3.14159 / 32768);      // behind = A near 32768
			if (Abs(Signed(A - CamAng)) < 3000)
				S += 1.5;
			if (S > BestS)
			{
				BestS = S;
				Best = C;
				BestA = A;
			}
		}
	}
	if (BestS <= -1000)
		return Eye + vect(0, 0, 45);
	CamAng = BestA;
	return Best;
}

function MoveCamera(float DT)
{
	local vector Eye, Look, Dir, HitL, HitN, Want;
	local rotator R;
	local float D, F, Back;
	local Pawn E;
	local bool bDead;

	bDead = DeadAt > 0 || !Alive(Cur);
	if (!bDead)
	{
		if (VSize(Cur.Location - LastLoc) > 300 + 1500 * DT)     // teleporter: jump along
		{
			bSnap = true;
			if (Shot == S_DRONE)
			{
				Goal = DroneSpot(Cur);
				CamPos = Goal;
			}
		}
		LastLoc = Cur.Location;
	}
	Look = LastLoc + vect(0, 0, 20);
	if (!bDead)
		E = Foe(Cur);
	F = 80;
	if (Shot == S_POV)
	{
		F = 90;
		if (!bDead)
		{
			CamPos = Cur.Location;
			CamPos.Z += Cur.EyeHeight;
			R = Cur.ViewRotation;
			if (bSnap)
				CamRot = Ease(R, R, 1);
			else
				CamRot = Ease(CamRot, R, DT * 14);
		}
		else                                                     // the eyes are gone: sink back, look at the spot
			CamRot = Ease(CamRot, rotator(LastLoc - vect(0, 0, 30) - CamPos), DT * 2);
	}
	else if (Shot == S_CHASE)
	{
		R = CamRot;
		if (!bDead)
		{
			R = ViewOf(Cur);
			R.Pitch = Clamp(Signed(R.Pitch), -6000, 4000) - 1400;
		}
		if (bSnap)
			CamRot = Ease(R, R, 1);
		else
			CamRot = Ease(CamRot, R, DT * 6);
		Eye = LastLoc + vect(0, 0, 25) + vect(0, 0, 1) * FMax(20, Cur.CollisionHeight);
		Dir = vector(CamRot);
		Back = 190 + 3 * FMax(0, Cur.CollisionRadius - 17);
		D = Back;
		if (Trace(HitL, HitN, Eye - Dir * (Back + 15), Eye, false, vect(8, 8, 8)) != None)
			D = FMax(30, VSize(HitL - Eye) - 10);
		if (bSnap || D < ChaseDist)
			ChaseDist = D;                                        // in at once, out slowly
		else
			ChaseDist += (D - ChaseDist) * FMin(1, DT * 3);
		CamPos = Eye - Dir * ChaseDist;
		F = 85;
	}
	else
	{
		if (E != None && VSize(E.Location - Look) < 1300 && FastTrace(E.Location, CamPos))
			Look = Look * 0.7 + E.Location * 0.3;                 // frame it together with its enemy
		if (Shot == S_DRONE && !bDead)
		{
			RefYaw += int(Signed(ViewOf(Cur).Yaw - RefYaw) * FMin(1, DT * 1.2));
			SpotAge += DT;
			if (SpotAge > 0.12)
			{
				Goal = DroneSpot(Cur);
				SpotAge = 0;
			}
			Want = CamPos + (Goal - CamPos) * FMin(1, DT * 2.8);
			if (!FastTrace(Want, CamPos) || !FastTrace(LastLoc, Want))
				Want = Goal;                                      // never glide through a wall
			CamPos = Want;
		}
		R = rotator(Look - CamPos);
		R.Pitch = Clamp(Signed(R.Pitch), -6500, 3000);
		if (bSnap)
			CamRot = Ease(R, R, 1);
		else
			CamRot = Ease(CamRot, R, DT * 6);
		if (Shot == S_FIXED)                                      // a long lens for something far away
			F = FClamp(114.6 * Atan(330 / FMax(VSize(LastLoc - CamPos), 100)), 42, 80);
	}
	if (bSnap)
		CamFOV = F;
	else
		CamFOV += (F - CamFOV) * FMin(1, DT * 1.5);
	bSnap = false;
}

event PlayerCalcView(out actor ViewActor, out vector CameraLocation, out rotator CameraRotation)
{
	local float T;

	T = Level.TimeSeconds;
	if (Cur == None || Cur.bDeleteMe)
	{
		ViewActor = self;
		CameraLocation = Location;
		CameraRotation = ViewRotation;
		return;
	}
	if (T != LastCalc || bSnap)
	{
		MoveCamera(FClamp(T - LastCalc, 0, 0.1));
		LastCalc = T;
		FOVAngle = CamFOV;
		DesiredFOV = CamFOV;
		DefaultFOV = CamFOV;
		SetLocation(CamPos);
		ViewRotation = CamRot;
	}
	// in first person the engine hides the body it looks out of
	ViewActor = self;
	ViewTarget = None;
	if (Shot == S_POV && DeadAt == 0 && Alive(Cur))
	{
		ViewActor = Cur;
		ViewTarget = Cur;
	}
	CameraLocation = CamPos;
	CameraRotation = CamRot;
}

// the bot's weapon in first person: the weapon draws itself as it does for a player, along the softened view
simulated event RenderOverlays(canvas Canvas)
{
	local Weapon W;
	local rotator R;

	if (Shot != S_POV || DeadAt > 0 || !Alive(Cur) || Cur.Weapon == None)
		return;
	W = Cur.Weapon;
	if (W != HandSet)
	{
		HandSet = W;
		W.setHand(-1);          // right hand; also scales the view offset, which a bot's weapon never gets
	}
	R = Cur.ViewRotation;
	Cur.ViewRotation = CamRot;
	W.RenderOverlays(Canvas);
	Cur.ViewRotation = R;
}

defaultproperties
{
	HUDType=Class'DDFilm.DDFilmHUD'
	FovAngle=90.000000
}
