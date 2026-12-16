program Magicmida;

{$IFDEF FPC}
  {$MODE Delphi}
{$ELSE}
  {$WEAKLINKRTTI ON}
  {$RTTI EXPLICIT METHODS([]) PROPERTIES([]) FIELDS([])}
{$ENDIF}

uses
{$IFDEF FPC}
  LCLIntf, LCLType, Interfaces,
{$ENDIF}
  Windows,
  SysUtils,
  TypInfo,
  Forms,
  Unit2 in 'Unit2.pas' {ThemidaUnpackerWnd},
  {$IFDEF CPUX86}
  Themida in 'Themida.pas',
  Patcher in 'Patcher.pas',
  {$ENDIF }
  {$IFDEF CPUX64}
  Themida64 in 'Themida64.pas',
  {$ENDIF }
  Utils in 'Utils.pas',
  Dumper in 'Dumper.pas',
  PEInfo in 'PEInfo.pas',
  BeaEngineDelphi in 'BeaEngineDelphi.pas',
  Tracer in 'Tracer.pas',
  AntiDumpFix in 'AntiDumpFix.pas',
  DebuggerCore in 'DebuggerCore.pas',
  ThemidaCommon in 'ThemidaCommon.pas',
  OneCoreUAP in 'OneCoreUAP.pas';

{$R *.res}

var
  CmdConsole: THandle = INVALID_HANDLE_VALUE;
  CmdLogFile: TextFile;
  CmdLogOpen: Boolean = False;

procedure ConsoleLog(MsgType: TLogMsgType; const Msg: string);
var
  Line: string;
  BytesWritten: DWORD;
begin
  Line := '[' + Copy(TypInfo.GetEnumName(TypeInfo(TLogMsgType), Ord(MsgType)), 3, 10) + '] ' + Msg;
  if CmdConsole <> INVALID_HANDLE_VALUE then
  begin
    WriteFile(CmdConsole, Line[1], Length(Line), BytesWritten, nil);
    WriteFile(CmdConsole, #13#10, 2, BytesWritten, nil);
  end;
  if CmdLogOpen then
  begin
    try
      Writeln(CmdLogFile, Line);
      Flush(CmdLogFile);
    except
    end;
  end;
end;

procedure CheckCommandlineInvocation;
begin
  if (ParamCount >= 1) and (ParamStr(1) = '/unpack') then
  begin
    // FPC leaves the RTL's stdout handle stale in a GUI-subsystem process
    // after AttachConsole, so Writeln never reached the terminal and the old
    // `finally Halt(0)` turned the failure into a silent exit 0.  Write the
    // log lines straight to the console handle instead, and tee them to a
    // file so headless runs still leave a trace.
    CmdConsole := GetStdHandle(STD_OUTPUT_HANDLE);
    if (CmdConsole = 0) or (CmdConsole = INVALID_HANDLE_VALUE) then
    begin
      if AttachConsole(ATTACH_PARENT_PROCESS) then
        CmdConsole := CreateFileW('CONOUT$', GENERIC_WRITE,
          FILE_SHARE_READ or FILE_SHARE_WRITE, nil, OPEN_EXISTING, 0, 0);
    end;
    AssignFile(CmdLogFile, 'magicmida-cli.log');
    Rewrite(CmdLogFile);
    CmdLogOpen := True;
    Log := ConsoleLog;

    if ParamCount < 2 then
    begin
      ConsoleLog(ltFatal, 'Usage: ' + ParamStr(0) + ' /unpack <filename>');
      Halt(1);
    end;

    try
      with {$IFDEF CPUX86}TTMDebugger{$ELSE}TTMDebugger64{$ENDIF}.Create(ParamStr(2), '', True) do
        try
          WaitFor;
        finally
          Free;
        end;
    except
      on E: Exception do
        ConsoleLog(ltFatal, E.ClassName + ': ' + E.Message);
    end;
    Halt(0);
  end;
end;


begin
  CheckCommandlineInvocation;

  Application.Initialize;
  Application.MainFormOnTaskbar := True;
  Application.CreateForm(TThemidaUnpackerWnd, ThemidaUnpackerWnd);
  Application.Run;
end.
