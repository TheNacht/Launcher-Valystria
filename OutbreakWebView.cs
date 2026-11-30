using System;
using System.Collections.Generic;
using System.IO;
using System.Threading.Tasks;
using System.Windows.Forms;
using Microsoft.Web.WebView2.Core;
using Microsoft.Web.WebView2.WinForms;

public sealed class OutbreakWebView : WebView2
{
    private const string Origin = "https://launcher.valystria.invalid";
    private const string Page = Origin + "/Muestra%20Valystria.html";
    private readonly Queue<string> messages = new Queue<string>();

    public async Task InitializeAsync(string assets, string profile)
    {
        var environment = await CoreWebView2Environment.CreateAsync(null, profile);
        await EnsureCoreWebView2Async(environment);
        var core = CoreWebView2;
        core.Settings.AreDevToolsEnabled = false;
        core.Settings.AreDefaultContextMenusEnabled = false;
        core.Settings.AreHostObjectsAllowed = false;
        core.Settings.IsStatusBarEnabled = false;
        core.SetVirtualHostNameToFolderMapping("launcher.valystria.invalid", assets, CoreWebView2HostResourceAccessKind.Deny);
        core.NavigationStarting += (sender, args) => args.Cancel = args.Uri != Page;
        core.FrameNavigationStarting += (sender, args) => args.Cancel = true;
        core.NewWindowRequested += (sender, args) => args.Handled = true;
        core.PermissionRequested += (sender, args) => args.State = CoreWebView2PermissionState.Deny;
        core.WebMessageReceived += (sender, args) => {
            if (args.Source == Page && args.WebMessageAsJson.Length <= 4096 && messages.Count < 40)
                messages.Enqueue(args.WebMessageAsJson);
        };
        core.Navigate(Page);
    }

    public string ReadMessage()
    {
        return messages.Count == 0 ? null : messages.Dequeue();
    }

    public void Send(string json)
    {
        if (CoreWebView2 != null) CoreWebView2.PostWebMessageAsJson(json);
    }
}
