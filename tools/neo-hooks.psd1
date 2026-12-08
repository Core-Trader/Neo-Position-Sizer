# Neo Position Sizer by CoreTrader: what Neo adds to upstream Position Sizer files.
# Used by tools/Update-Upstream.ps1 (to carry Neo onto a new upstream release) and by
# tools/Test-NeoHooks.ps1 (to check that nothing was lost). Paths are relative to MQL5/Experts/NeoPositionSizer.
@{
    # Upstream file name => Neo file name.
    RenameMap = @{ 'Position Sizer.mq5' = 'NeoPositionSizer.mq5' }

    # Lines Neo owns in an upstream file. Upstream's changes to these lines are not merged:
    # upstream bumps VERSION every release, and Neo's VERSION is Neo's own number.
    Pins = @(
        @{ File = 'NeoPositionSizer.mq5'; Pattern = '^#define VERSION ' }
    )

    # Files whose upstream version number Neo names (relative to the repository root).
    VersionFiles = @(
        'MQL5/Experts/NeoPositionSizer/NeoPositionSizer.mq5',
        'MQL5/Experts/NeoPositionSizer/Position Sizer.mqh',
        'MQL5/Experts/NeoPositionSizer/Defines.mqh',
        'MQL5/Experts/NeoPositionSizer/NeoSignals.mqh',
        'MQL5/Experts/NeoPositionSizer/NeoSignalBridge.mqh',
        'MQL5/Experts/NeoPositionSizer/NeoSelfTest.mqh',
        'MQL5/Experts/NeoPositionSizer/NeoSelfTest.mq5',
        'MQL5/Experts/NeoPositionSizer/SignalClipboard.mqh',
        'MQL5/Experts/NeoPositionSizer/SignalDashboard.mqh',
        'MQL5/Experts/NeoPositionSizer/SignalInput.mqh',
        'MQL5/Experts/NeoPositionSizer/SignalReview.mqh',
        'MQL5/Experts/NeoPositionSizer/SignalTelegram.mqh',
        'MQL5/Experts/NeoPositionSizer/SignalTelegramTrade.mqh',
        'NOTICE',
        'README.md'
    )

    # Every Neo hook in an upstream file. Function: the hook must be inside that function's body.
    Hooks = @(
        # NeoPositionSizer.mq5 (upstream Position Sizer.mq5)
        @{ File = 'NeoPositionSizer.mq5'; Name = 'credit header'; Text = '//|          Neo Position Sizer: modified by CoreTrader, based on    |' }
        @{ File = 'NeoPositionSizer.mq5'; Name = 'Neo version name'; Text = '#define NEO_VERSION_NAME "' }
        @{ File = 'NeoPositionSizer.mq5'; Name = 'upstream version define'; Text = '#define UPSTREAM_POSITION_SIZER_VERSION "' }
        @{ File = 'NeoPositionSizer.mq5'; Name = 'EA description'; Text = '#property description "Neo Position Sizer ' }
        @{ File = 'NeoPositionSizer.mq5'; Name = 'Neo signal includes'; Text = '#include "NeoSignals.mqh"' }
        @{ File = 'NeoPositionSizer.mq5'; Name = 'SL label on by default'; Text = 'bool ShowAdditionalSLLabel = true;' }
        @{ File = 'NeoPositionSizer.mq5'; Name = 'TP label on by default'; Text = 'bool ShowAdditionalTPLabel = true;' }
        @{ File = 'NeoPositionSizer.mq5'; Name = 'entry label on by default'; Text = 'bool ShowAdditionalEntryLabel = true;' }
        @{ File = 'NeoPositionSizer.mq5'; Name = 'Telegram input group'; Text = 'input group "Neo Position Sizer: Telegram signals"' }
        @{ File = 'NeoPositionSizer.mq5'; Name = 'Telegram trading input'; Text = 'input bool AllowTelegramTrading = false;' }
        @{ File = 'NeoPositionSizer.mq5'; Name = 'Telegram message age input'; Text = 'input int TelegramMaxMessageAgeSeconds = ' }
        @{ File = 'NeoPositionSizer.mq5'; Name = 'Neo bridge include'; Text = '#include "NeoSignalBridge.mqh"' }
        @{ File = 'NeoPositionSizer.mq5'; Name = 'panel caption'; Function = 'OnInit'; Text = 'PanelCaptionBase = "Neo Position Sizer (ver. " + NEO_VERSION_NAME + ")";' }
        @{ File = 'NeoPositionSizer.mq5'; Name = 'panel create caption'; Function = 'OnInit'; Text = 'ExtDialog.Create(0, "Neo Position Sizer (ver. " + NEO_VERSION_NAME + ")"' }
        @{ File = 'NeoPositionSizer.mq5'; Name = 'Telegram setup in OnInit'; Function = 'OnInit'; Text = 'NeoTelegramInit();' }
        @{ File = 'NeoPositionSizer.mq5'; Name = 'chart-switch signal in OnInit'; Function = 'OnInit'; Text = 'NeoReapplyChartSwitchSignal();' }
        @{ File = 'NeoPositionSizer.mq5'; Name = 'Telegram cleanup in OnDeinit'; Function = 'OnDeinit'; Text = 'NeoTelegramDeinit();' }
        @{ File = 'NeoPositionSizer.mq5'; Name = 'Telegram poll in OnTimer'; Function = 'OnTimer'; Text = 'PollPositionSizerTelegramIfDue();' }

        # Position Sizer.mqh
        @{ File = 'Position Sizer.mqh'; Name = 'credit header'; Text = '//|          Neo Position Sizer: modified by CoreTrader, based on    |' }
        @{ File = 'Position Sizer.mqh'; Name = 'signal controls'; Text = 'CButton          m_BtnSignalClipboard;' }
        @{ File = 'Position Sizer.mqh'; Name = 'signal status label'; Text = 'CLabel           m_LblSignalStatus;' }
        @{ File = 'Position Sizer.mqh'; Name = 'second status line'; Text = 'CLabel           m_LblSignalStatus2;' }
        @{ File = 'Position Sizer.mqh'; Name = 'status wraps to fit the panel'; Text = 'SplitPositionSizerStatus(message, font, NEO_SIGNAL_STATUS_FONT_SIZE, m_DPIScale, max_width, line1, line2);' }
        @{ File = 'Position Sizer.mqh'; Name = 'second status line laid out'; Function = 'MoveAndResize'; Text = 'm_LblSignalStatus2.Move(' }
        @{ File = 'Position Sizer.mqh'; Name = 'second status line shown on Main tab'; Function = 'ShowMain'; Text = 'if (SignalStatusWrapped) m_LblSignalStatus2.Show();' }
        @{ File = 'Position Sizer.mqh'; Name = 'signal status setter'; Text = 'void             SetSignalStatus(const string message,const bool error=false)' }
        @{ File = 'Position Sizer.mqh'; Name = 'Telegram risk setter'; Text = 'void             SetRiskPercentFromTelegram(const double risk)' }
        @{ File = 'Position Sizer.mqh'; Name = 'Telegram lots setter'; Text = 'void             SetPositionSizeFromTelegram(const double lots)' }
        @{ File = 'Position Sizer.mqh'; Name = 'paste event'; Text = 'ON_EVENT(ON_CLICK, m_BtnSignalClipboard, OnClickBtnSignalClipboard)' }
        @{ File = 'Position Sizer.mqh'; Name = 'paste button created'; Function = 'CreateObjects'; Text = '"m_BtnSignalClipboard", "Paste from clipboard"' }
        @{ File = 'Position Sizer.mqh'; Name = 'signal rows laid out'; Function = 'MoveAndResize'; Text = 'int signal_row = ref_point + col_height;' }
        @{ File = 'Position Sizer.mqh'; Name = 'signal rows shown on Main tab'; Function = 'ShowMain'; Text = 'm_BtnSignalClipboard.Show();' }
        @{ File = 'Position Sizer.mqh'; Name = 'paste handler'; Function = 'OnClickBtnSignalClipboard'; Text = 'ApplyPositionSizerSignalText(text, "clipboard");' }

        # Defines.mqh
        @{ File = 'Defines.mqh'; Name = 'credit header'; Text = '//|          Neo Position Sizer: modified by CoreTrader, based on    |' }
        @{ File = 'Defines.mqh'; Name = 'images from the Neo folder'; Text = '#resource "\\Experts\\NeoPositionSizer\\Images\\CheckBoxOnDark.bmp"' }

        # Neo's own files.
        @{ File = 'NeoSignals.mqh'; Name = 'Neo signal includes file'; Text = '#include "SignalTelegram.mqh"' }
        @{ File = 'NeoSignalBridge.mqh'; Name = 'self-test entry point'; Function = 'NeoReapplyChartSwitchSignal'; Text = 'NeoRunSelfTest();' }
    )

    # Upstream text that must not be left in Neo's files.
    Absent = @(
        @{ File = 'Defines.mqh'; Name = 'upstream image paths'; Text = '#resource "Images\\' }
        @{ File = 'NeoPositionSizer.mq5'; Name = 'upstream panel caption'; Text = ' "Position Sizer (ver. " + VERSION' }
    )
}
