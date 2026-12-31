class FrameRules extends GameRules;

function ModifyPlayerSpawnClass(string Options, out class<PlayerPawn> AClass)
{
    AClass = class'FrameEye';
}

defaultproperties
{
    bNotifyLogin=True
}
