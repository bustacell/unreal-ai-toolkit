// One camera pose per captured frame. The game clock can run at a different rate.
class FrameEye extends UnrealSpectator config(DDFrame);

var config vector P[128], Q[128], A[128], B[128], StartRun[128], EndRun[128];
var config float F[128], G[128], Arc[128];
var config int N[128], Runner[128], Count, Stride;
var config int LampCount, TestCount;
var config vector LampPos[32], TestFrom[32], TestTo[32];
var config byte Hue[32], Sat[32], Radius[32], Bright[32];
var int ShotNum, FrameNo, Warm;
var bool Ending;
var FrameRunner Hero;

function Setup()
{
    local int i;
    local FrameLamp L;
    local actor Hit;
    local vector Point, Normal;
    local Rifle R;

    Level.TimeDilation = 0.25;
    Hero = Spawn(class'FrameRunner',,,P[0]);
    for (i=0; i<Min(LampCount,32); i++)
    {
        L = Spawn(class'FrameLamp',,,LampPos[i]);
        if (L != None)
        {
            L.LightHue = Hue[i];
            L.LightSaturation = Sat[i];
            L.LightRadius = Radius[i];
            L.LightBrightness = Bright[i];
        }
    }
    for (i=0; i<Min(TestCount,32); i++)
    {
        Hit = Trace(Point,Normal,TestTo[i],TestFrom[i],false);
        Log("DDFrame trace " $ i $ " clear=" $ FastTrace(TestTo[i],TestFrom[i]) $ " actor=" $ Hit $ " impact=" $ Point);
    }
    foreach AllActors(class'Rifle',R)
        Log("DDFrame rifle " $ R $ " " $ R.Location);
}

function PlaceRunner(int i)
{
    local vector V;
    local float t, dist;

    if (Hero == None)
        return;
    Hero.bHidden = Runner[i] == 0;
    if (Hero.bHidden)
        return;
    t = float(FrameNo) / FMax(1,N[i]-1);
    V = EndRun[i] - StartRun[i];
    Hero.SetLocation(StartRun[i]+V*t);
    Hero.SetRotation(rotator(V));
    dist = VSize(V)*t/189.0;
    Hero.AnimSequence = 'RunSm';
    Hero.AnimFrame = dist-int(dist);
    Hero.AnimRate = 0;
}

event PlayerCalcView(out actor ViewActor, out vector CameraLocation, out rotator CameraRotation)
{
    local float t;
    local int i;

    i = Min(ShotNum,127);
    t = float(FrameNo) / FMax(1,N[i]-1);
    if (Runner[i] == 0)
        t = t*t*(3-2*t);
    ViewActor = self;
    CameraLocation = P[i]+t*(Q[i]-P[i])+vect(0,0,1)*Arc[i]*4*t*(1-t);
    CameraRotation = rotator(A[i]+t*(B[i]-A[i])-CameraLocation);
    ViewRotation = CameraRotation;
    FOVAngle = F[i]+t*(G[i]-F[i]);
    DesiredFOV = FOVAngle;
    DefaultFOV = FOVAngle;
}

function RenderFrame(canvas C)
{
    if (Ending)
        return;
    if (ShotNum >= Min(Count,128))
    {
        Ending = true;
        ConsoleCommand("exit");
        return;
    }
    if (Warm == 4)
        Setup();
    if (Warm < 20)
    {
        PlaceRunner(ShotNum);
        Warm++;
        return;
    }
    if (FrameNo == 0)
        Log("DDFrame shot " $ ShotNum $ " size=" $ C.SizeX $ " x " $ C.SizeY);
    ConsoleCommand("shot");
    FrameNo += Max(1,Stride);
    if (FrameNo >= N[ShotNum])
    {
        ShotNum++;
        FrameNo = 0;
        Warm = 17;
    }
    else
        PlaceRunner(ShotNum);
}

simulated event RenderOverlays(canvas C) {}
exec function ShowMenu() { ConsoleCommand("exit"); }

defaultproperties
{
    HUDType=Class'DDFrame.FrameHUD'
}
