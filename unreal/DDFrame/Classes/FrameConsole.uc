class FrameConsole extends Console;

event Message(PlayerReplicationInfo PRI, coerce string Msg, name N) {}

event PostRender(canvas C)
{
    local FrameEye E;
    E = FrameEye(Viewport.Actor);
    if (E != None)
        E.RenderFrame(C);
}
