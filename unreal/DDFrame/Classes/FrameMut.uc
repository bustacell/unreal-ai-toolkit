class FrameMut extends Mutator;

function PostBeginPlay()
{
    local FrameRules R;
    Super.PostBeginPlay();
    if (Level.NetMode != NM_Standalone)
        return;
    R = Spawn(class'FrameRules');
    R.AddSelfToGame();
}
