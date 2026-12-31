# iso.ps1
# Official Windows (8.1, 10, 11) & Windows Server (2012 R2 - 2025) ISO Downloader (via Microsoft / Fido)
# and UEFI-compatible Bootable USB Creator (with automatic >4GB install.wim FAT32 splitting via DISM).

function Get-WindowsIsoCatalog {
    return @(
        [PSCustomObject]@{ Id = 'Win11'; Name = 'Windows 11 (All Releases & Editions)'; Engine = 'Fido'; FidoWin = '11'; EvalUrl = 'https://www.microsoft.com/software-download/windows11' },
        [PSCustomObject]@{ Id = 'Win10'; Name = 'Windows 10 (All Releases & Editions)'; Engine = 'Fido'; FidoWin = '10'; EvalUrl = 'https://www.microsoft.com/software-download/windows10ISO' },
        [PSCustomObject]@{ Id = 'Win81'; Name = 'Windows 8.1'; Engine = 'Fido'; FidoWin = '8.1'; EvalUrl = 'https://www.microsoft.com/software-download/windows8ISO' },
        # IsoUrl = Microsoft's own direct fwlink to the en-US x64 evaluation ISO (as linked from the Evaluation Center).
        [PSCustomObject]@{ Id = 'Srv2025'; Name = 'Windows Server 2025 (Evaluation)'; Engine = 'EvalCenter'; FidoWin = ''; EvalUrl = 'https://www.microsoft.com/en-us/evalcenter/download-windows-server-2025'; IsoUrl = 'https://go.microsoft.com/fwlink/?linkid=2293312&clcid=0x409&culture=en-us&country=us' },
        [PSCustomObject]@{ Id = 'Srv2022'; Name = 'Windows Server 2022 (Evaluation)'; Engine = 'EvalCenter'; FidoWin = ''; EvalUrl = 'https://www.microsoft.com/en-us/evalcenter/download-windows-server-2022'; IsoUrl = 'https://go.microsoft.com/fwlink/p/?LinkID=2195280&clcid=0x409&culture=en-us&country=US' },
        [PSCustomObject]@{ Id = 'Srv2019'; Name = 'Windows Server 2019 (Evaluation)'; Engine = 'EvalCenter'; FidoWin = ''; EvalUrl = 'https://www.microsoft.com/en-us/evalcenter/download-windows-server-2019'; IsoUrl = 'https://go.microsoft.com/fwlink/p/?LinkID=2195167&clcid=0x409&culture=en-us&country=US' },
        [PSCustomObject]@{ Id = 'Srv2016'; Name = 'Windows Server 2016 (Evaluation)'; Engine = 'EvalCenter'; FidoWin = ''; EvalUrl = 'https://www.microsoft.com/en-us/evalcenter/download-windows-server-2016'; IsoUrl = 'https://go.microsoft.com/fwlink/p/?LinkID=2195174&clcid=0x409&culture=en-us&country=US' },
        [PSCustomObject]@{ Id = 'Srv2012R2'; Name = 'Windows Server 2012 R2 (Evaluation)'; Engine = 'EvalCenter'; FidoWin = ''; EvalUrl = 'https://www.microsoft.com/en-us/evalcenter/evaluate-windows-server-2012-r2'; IsoUrl = 'https://go.microsoft.com/fwlink/p/?LinkID=2195443&clcid=0x409&culture=en-us&country=US' }
    )
}

# Media Creation Tool catalogs: signed Microsoft CABs listing the direct ESD downloads (with SHA1).
# Unlike the software-download page these are not behind Microsoft's anti-bot "Sentinel" check.
$script:MctCatalogUrls = @{
    '11' = 'https://go.microsoft.com/fwlink/?linkid=2156292'
    '10' = 'https://go.microsoft.com/fwlink/?LinkId=841361'
}

# Windows 10 1607 (build 14393.447, Jan 2017 refresh): the Media Creation Tool ESDs still on Microsoft's server.
# Taken from Microsoft's own 1607 MCT catalog (Products_20170116.cab) and checked one by one in 2026-12: only files
# that still download are listed. Each file name ends in its SHA1, which is checked again after the download.
# Columns: language, architecture, kind (Combined = Home/Pro/Education; CombinedN = the N editions without Media
# Player; CombinedSL = Home Single Language; CombinedChina = Home China), size, path on fg.ds.b1.download.windowsupdate.com.
$script:Win10_1607Esd = @'
ar-sa x64 CombinedSL 3933936339 d/Updt/2017/01/14393.0.161119-1705.rs1_refresh_clientcombinedsl_ret_x64fre_ar-sa_0bf106ef7a974b4ac367c054438cbc755af10d0c.esd
ar-sa x86 CombinedSL 3051947404 d/Updt/2017/01/14393.0.161119-1705.rs1_refresh_clientcombinedsl_ret_x86fre_ar-sa_5adb673db8464ef22f61aa7feef4f91c17a25ccf.esd
bg-bg x64 Combined 3489492712 d/Updt/2017/01/14393.0.161119-1705.rs1_refresh_clientcombined_ret_x64fre_bg-bg_43a37f817a54bc227ef6e06275ffdffa35f4162e.esd
bg-bg x64 CombinedN 3295402538 c/Updt/2017/01/14393.0.161119-1705.rs1_refresh_clientcombinedn_ret_x64fre_bg-bg_5879af091823ef733c7c97276c38a98e2418684c.esd
bg-bg x86 Combined 2682731874 d/Updt/2017/01/14393.0.161119-1705.rs1_refresh_clientcombined_ret_x86fre_bg-bg_9f00188000444a2940802d7ff265be61e15f8204.esd
bg-bg x86 CombinedN 2524401628 c/Updt/2017/01/14393.0.161119-1705.rs1_refresh_clientcombinedn_ret_x86fre_bg-bg_2ac88ed4f546f3718e706454105edca26907a42d.esd
cs-cz x64 CombinedN 3290067132 d/Updt/2017/01/14393.0.161119-1705.rs1_refresh_clientcombinedn_ret_x64fre_cs-cz_b3536c7b375b60f457f60c798b04d2211ac5b678.esd
cs-cz x86 Combined 2697141506 c/Updt/2017/01/14393.0.161119-1705.rs1_refresh_clientcombined_ret_x86fre_cs-cz_09f6de5e9521f3b1a888ce325d9ca1cb4721da3b.esd
cs-cz x86 CombinedN 2516069338 d/Updt/2017/01/14393.0.161119-1705.rs1_refresh_clientcombinedn_ret_x86fre_cs-cz_28ae48810de39595a88517f0d0c9b3f34b5e9bdf.esd
da-dk x64 Combined 3524001832 c/Updt/2017/01/14393.0.161119-1705.rs1_refresh_clientcombined_ret_x64fre_da-dk_79d596ce71b18896526e41af3d2bb32ab2be8a2c.esd
da-dk x86 Combined 2710194898 c/Updt/2017/01/14393.0.161119-1705.rs1_refresh_clientcombined_ret_x86fre_da-dk_f70820066f90a621c533b9b9b34852072258f8f6.esd
da-dk x86 CombinedN 2561293532 d/Updt/2017/01/14393.0.161119-1705.rs1_refresh_clientcombinedn_ret_x86fre_da-dk_707394835eb08a426bf03fb5fa55c2e4b1dadbe3.esd
de-de x64 Combined 3709877318 d/Updt/2017/01/14393.0.161119-1705.rs1_refresh_clientcombined_ret_x64fre_de-de_88e7439ca7eaf69dc1fffc86414ef3cb4e6b3103.esd
de-de x64 CombinedN 3391206862 d/Updt/2017/01/14393.0.161119-1705.rs1_refresh_clientcombinedn_ret_x64fre_de-de_eef6cde5a2a46a31873b533b57d0d31afd55f290.esd
de-de x86 Combined 2933260452 d/Updt/2017/01/14393.0.161119-1705.rs1_refresh_clientcombined_ret_x86fre_de-de_9f3a616c241af7d6f702f3ed2b84b1d8e9cc4cc1.esd
de-de x86 CombinedN 2635776398 d/Updt/2017/01/14393.0.161119-1705.rs1_refresh_clientcombinedn_ret_x86fre_de-de_798cbfd842b0d791cda303f5dceffa2d5eab90dd.esd
el-gr x64 Combined 3519303136 d/Updt/2017/01/14393.0.161119-1705.rs1_refresh_clientcombined_ret_x64fre_el-gr_4459a4216747d84f8460413b15fbf2f3b8b5e3f1.esd
el-gr x86 Combined 2715034610 d/Updt/2017/01/14393.0.161119-1705.rs1_refresh_clientcombined_ret_x86fre_el-gr_86c51627623fc4135e167521cf386613bb010ee7.esd
el-gr x86 CombinedN 2510301064 d/Updt/2017/01/14393.0.161119-1705.rs1_refresh_clientcombinedn_ret_x86fre_el-gr_331907dc1a2c3ac0f545c09b9fb17168acac3367.esd
en-gb x64 CombinedN 3359086008 d/Updt/2017/01/14393.0.161119-1705.rs1_refresh_clientcombinedn_ret_x64fre_en-gb_c0054fb3820dda193d9a45370c3ea701051bec3a.esd
en-gb x64 CombinedSL 4088293748 d/Updt/2017/01/14393.0.161119-1705.rs1_refresh_clientcombinedsl_ret_x64fre_en-gb_6b502d9aabd84486bf4f7992c3dede3e8b23783a.esd
en-gb x86 CombinedN 2616093238 d/Updt/2017/01/14393.0.161119-1705.rs1_refresh_clientcombinedn_ret_x86fre_en-gb_ea1292cdd5186a58aeb4aa20036aa2d79dd8dcb0.esd
en-gb x86 CombinedSL 3214391668 d/Updt/2017/01/14393.0.161119-1705.rs1_refresh_clientcombinedsl_ret_x86fre_en-gb_69852557c5118279e75971a20ac592a385a3878d.esd
en-us x64 CombinedN 3366617566 d/Updt/2017/01/14393.0.161119-1705.rs1_refresh_clientcombinedn_ret_x64fre_en-us_c4f7beb09513622a4324e09e6655f481b4696274.esd
en-us x86 CombinedN 2616114044 d/Updt/2017/01/14393.0.161119-1705.rs1_refresh_clientcombinedn_ret_x86fre_en-us_4362e25e7e217a53d957906dc48e0fda976b34e7.esd
en-us x86 CombinedSL 3326566210 d/Updt/2017/01/14393.0.161119-1705.rs1_refresh_clientcombinedsl_ret_x86fre_en-us_4c8235ca6330e2c248127d598e71d25ddfe6fe75.esd
es-es x64 CombinedSL 4004855084 c/Updt/2017/01/14393.0.161119-1705.rs1_refresh_clientcombinedsl_ret_x64fre_es-es_7a53168156c45cf476bb21ec9fd422dd770f6ca1.esd
es-es x86 CombinedN 2614816316 d/Updt/2017/01/14393.0.161119-1705.rs1_refresh_clientcombinedn_ret_x86fre_es-es_b2b8a8563f294edb635e517ac19522715f37a04c.esd
es-es x86 CombinedSL 3110191634 c/Updt/2017/01/14393.0.161119-1705.rs1_refresh_clientcombinedsl_ret_x86fre_es-es_bf49a5ae4474ac3c2cb159b4008ba54543999d61.esd
es-mx x86 CombinedSL 3055416092 d/Updt/2017/01/14393.0.161119-1705.rs1_refresh_clientcombinedsl_ret_x86fre_es-mx_f6fa45cfccda1b764de2977c831d0559b7b39985.esd
et-ee x64 Combined 3464393100 c/Updt/2017/01/14393.0.161119-1705.rs1_refresh_clientcombined_ret_x64fre_et-ee_92fc55c523bd81be08bd8b50bccfbe853df30c1f.esd
et-ee x86 Combined 2669005528 c/Updt/2017/01/14393.0.161119-1705.rs1_refresh_clientcombined_ret_x86fre_et-ee_d7703444f83402563e6853817d1904f14c78a37f.esd
et-ee x86 CombinedN 2506807482 c/Updt/2017/01/14393.0.161119-1705.rs1_refresh_clientcombinedn_ret_x86fre_et-ee_0358a59d811d2af1d999e405652707576e38c521.esd
fi-fi x64 Combined 3513969318 d/Updt/2017/01/14393.0.161119-1705.rs1_refresh_clientcombined_ret_x64fre_fi-fi_53893ff0f4370d0005bb63ae2fa29344412371c3.esd
fi-fi x64 CombinedN 3309105364 c/Updt/2017/01/14393.0.161119-1705.rs1_refresh_clientcombinedn_ret_x64fre_fi-fi_af51636a9851fea6ccf48f87c72302e956268e64.esd
fi-fi x86 Combined 2706858592 d/Updt/2017/01/14393.0.161119-1705.rs1_refresh_clientcombined_ret_x86fre_fi-fi_fae641a1d0cbb63443cafe98e9488dd58a976c60.esd
fi-fi x86 CombinedN 2547800466 c/Updt/2017/01/14393.0.161119-1705.rs1_refresh_clientcombinedn_ret_x86fre_fi-fi_e4489890ae719e6fe2318cc96549504067639174.esd
fr-ca x64 Combined 3574947856 d/Updt/2017/01/14393.0.161119-1705.rs1_refresh_clientcombined_ret_x64fre_fr-ca_71019baa9553ef53815fb279c1ccc8146556d326.esd
fr-ca x86 Combined 2750462370 d/Updt/2017/01/14393.0.161119-1705.rs1_refresh_clientcombined_ret_x86fre_fr-ca_c2145ae9d25e7d09b8f0d839339f7173aeee38c6.esd
fr-fr x64 CombinedN 3373844646 d/Updt/2017/01/14393.0.161119-1705.rs1_refresh_clientcombinedn_ret_x64fre_fr-fr_d4e206db859ae8f44d1de2330b8b17c1876a8acb.esd
fr-fr x64 CombinedSL 4069372674 c/Updt/2017/01/14393.0.161119-1705.rs1_refresh_clientcombinedsl_ret_x64fre_fr-fr_ef656b490f715bdae4addc6fa396bde79bd1afee.esd
fr-fr x86 CombinedN 2617775984 d/Updt/2017/01/14393.0.161119-1705.rs1_refresh_clientcombinedn_ret_x86fre_fr-fr_b4e2440a3729d7c6e4a3808d5291029fa3132f03.esd
fr-fr x86 CombinedSL 3201532084 c/Updt/2017/01/14393.0.161119-1705.rs1_refresh_clientcombinedsl_ret_x86fre_fr-fr_e38f807c08979198fda89965b971fb9a48e92ce1.esd
he-il x64 Combined 3503803582 d/Updt/2017/01/14393.0.161119-1705.rs1_refresh_clientcombined_ret_x64fre_he-il_b7169bf7da967b3c07970b0eb3b0339c54e77af2.esd
he-il x86 Combined 2700283962 d/Updt/2017/01/14393.0.161119-1705.rs1_refresh_clientcombined_ret_x86fre_he-il_cf7beb8282797ffecd4adda0d1e1949ffc641a13.esd
hr-hr x64 CombinedN 3282157638 d/Updt/2017/01/14393.0.161119-1705.rs1_refresh_clientcombinedn_ret_x64fre_hr-hr_d231ebafb39dff71346890d4e15f62afc3a55bc5.esd
hr-hr x86 Combined 2682030504 d/Updt/2017/01/14393.0.161119-1705.rs1_refresh_clientcombined_ret_x86fre_hr-hr_fbae3e6857e0251fbe1f050aba93f6b35be20c2a.esd
hr-hr x86 CombinedN 2503844040 d/Updt/2017/01/14393.0.161119-1705.rs1_refresh_clientcombinedn_ret_x86fre_hr-hr_a92c6f2a8fac70fc55d207cea0709e9823803b14.esd
hu-hu x64 Combined 3497428510 c/Updt/2017/01/14393.0.161119-1705.rs1_refresh_clientcombined_ret_x64fre_hu-hu_65e1d308e6e906e589ac419107ce496f4a8f5048.esd
hu-hu x86 Combined 2704022354 c/Updt/2017/01/14393.0.161119-1705.rs1_refresh_clientcombined_ret_x86fre_hu-hu_3909e31dc6f973fce739d873800a4d66b7aaf488.esd
hu-hu x86 CombinedN 2535171342 c/Updt/2017/01/14393.0.161119-1705.rs1_refresh_clientcombinedn_ret_x86fre_hu-hu_b9fc440c85628a690f75432f9fc19fad32bbd10d.esd
it-it x64 Combined 3548764380 c/Updt/2017/01/14393.0.161119-1705.rs1_refresh_clientcombined_ret_x64fre_it-it_6686b3651849b71ab808d859bdb631717ee5993e.esd
it-it x86 Combined 2741145558 c/Updt/2017/01/14393.0.161119-1705.rs1_refresh_clientcombined_ret_x86fre_it-it_51fc3ae8722ba3c95ce1495412a2eec4e0b4ad7b.esd
it-it x86 CombinedN 2560795802 d/Updt/2017/01/14393.0.161119-1705.rs1_refresh_clientcombinedn_ret_x86fre_it-it_304de1b9d10b2a0183b27b33737bb505492adb11.esd
ja-jp x86 Combined 2962547830 c/Updt/2017/01/14393.0.161119-1705.rs1_refresh_clientcombined_ret_x86fre_ja-jp_800cf0e66521630a31345f82a48657029f32986d.esd
ko-kr x64 Combined 3581242556 d/Updt/2017/01/14393.0.161119-1705.rs1_refresh_clientcombined_ret_x64fre_ko-kr_f26e25737038fa01a03873fa867e7937bbf4c818.esd
ko-kr x86 Combined 2773448436 d/Updt/2017/01/14393.0.161119-1705.rs1_refresh_clientcombined_ret_x86fre_ko-kr_87de5b96cdcf9956d27d084318a4a901947de445.esd
lt-lt x64 Combined 3438922476 d/Updt/2017/01/14393.0.161119-1705.rs1_refresh_clientcombined_ret_x64fre_lt-lt_72e70f669e087b37a3f2be45c4c12881b36ca20e.esd
lt-lt x64 CombinedN 3250759682 c/Updt/2017/01/14393.0.161119-1705.rs1_refresh_clientcombinedn_ret_x64fre_lt-lt_c7ec3951f986fa58aadd3d0a68325f5f88616938.esd
lt-lt x86 Combined 2671713542 d/Updt/2017/01/14393.0.161119-1705.rs1_refresh_clientcombined_ret_x86fre_lt-lt_0f31d29fe9d9831ad6ba2d8f25d08f643b25aee5.esd
lt-lt x86 CombinedN 2508020970 c/Updt/2017/01/14393.0.161119-1705.rs1_refresh_clientcombinedn_ret_x86fre_lt-lt_f5e7342c3d7772846d9f0877cfeeacc229072484.esd
lv-lv x64 Combined 3443696120 d/Updt/2017/01/14393.0.161119-1705.rs1_refresh_clientcombined_ret_x64fre_lv-lv_b1dabefe3a6bbcc982596060aab9d4eab8191560.esd
lv-lv x86 Combined 2675200450 d/Updt/2017/01/14393.0.161119-1705.rs1_refresh_clientcombined_ret_x86fre_lv-lv_4493457551640c9e3c50d73d201ea4842fbdfac9.esd
lv-lv x86 CombinedN 2507340438 c/Updt/2017/01/14393.0.161119-1705.rs1_refresh_clientcombinedn_ret_x86fre_lv-lv_1a5df507871cae77ba36197297f910f96f0684ee.esd
nb-no x64 Combined 3503301391 c/Updt/2017/01/14393.0.161119-1705.rs1_refresh_clientcombined_ret_x64fre_nb-no_acea5353d00dc56e4c28abf74f74b982bac6f8f4.esd
nb-no x64 CombinedN 3285377172 d/Updt/2017/01/14393.0.161119-1705.rs1_refresh_clientcombinedn_ret_x64fre_nb-no_4c5fa1c608be12c25e70a8c7041f62762e46d7e4.esd
nb-no x86 Combined 2700192998 c/Updt/2017/01/14393.0.161119-1705.rs1_refresh_clientcombined_ret_x86fre_nb-no_0fa96efab19debb7f08398c7f017b850758a5925.esd
nb-no x86 CombinedN 2531383580 d/Updt/2017/01/14393.0.161119-1705.rs1_refresh_clientcombinedn_ret_x86fre_nb-no_1f5e4d2cc2979669f3d96bebebcd26479b7cc060.esd
nl-nl x64 Combined 3496242440 c/Updt/2017/01/14393.0.161119-1705.rs1_refresh_clientcombined_ret_x64fre_nl-nl_a7b2361098be4fb3e84832566245c681f0949a63.esd
nl-nl x64 CombinedN 3289955524 d/Updt/2017/01/14393.0.161119-1705.rs1_refresh_clientcombinedn_ret_x64fre_nl-nl_a9d671e3f0fd6b528a999d9c0b07e124784d0f09.esd
nl-nl x86 Combined 2726794276 c/Updt/2017/01/14393.0.161119-1705.rs1_refresh_clientcombined_ret_x86fre_nl-nl_8775e72890a5436ee229fd550e773d0b206a6372.esd
nl-nl x86 CombinedN 2509907774 d/Updt/2017/01/14393.0.161119-1705.rs1_refresh_clientcombinedn_ret_x86fre_nl-nl_4776f9e493aa0493cd2b714febe1d3adcfd1ee88.esd
pl-pl x86 Combined 2674134156 d/Updt/2017/01/14393.0.161119-1705.rs1_refresh_clientcombined_ret_x86fre_pl-pl_2c3eec3e748082536e7798c5e1e3b3b5c5b8e70c.esd
pl-pl x86 CombinedN 2526122290 c/Updt/2017/01/14393.0.161119-1705.rs1_refresh_clientcombinedn_ret_x86fre_pl-pl_0f70a1b50f5c0c92101613349d6befcfbaa8d976.esd
pt-br x86 CombinedSL 3074089460 c/Updt/2017/01/14393.0.161119-1705.rs1_refresh_clientcombinedsl_ret_x86fre_pt-br_d8a1db4e07d2bdd4c60a196d7b6c967d53a9e215.esd
pt-pt x64 CombinedN 3290125868 c/Updt/2017/01/14393.0.161119-1705.rs1_refresh_clientcombinedn_ret_x64fre_pt-pt_02ea84691ff1c33b7fd2d20b2d63ce7204e5762a.esd
pt-pt x64 CombinedSL 3893029364 c/Updt/2017/01/14393.0.161119-1705.rs1_refresh_clientcombinedsl_ret_x64fre_pt-pt_9bee2a892974901cf4eaf188660073c9b658fe4b.esd
pt-pt x86 CombinedN 2543748828 c/Updt/2017/01/14393.0.161119-1705.rs1_refresh_clientcombinedn_ret_x86fre_pt-pt_42a13fa0b2912820998f227a483f3b0430a49540.esd
pt-pt x86 CombinedSL 3018023482 c/Updt/2017/01/14393.0.161119-1705.rs1_refresh_clientcombinedsl_ret_x86fre_pt-pt_ee873357d036e739d4646cf9918294e411ff96ad.esd
ro-ro x86 Combined 2682333740 c/Updt/2017/01/14393.0.161119-1705.rs1_refresh_clientcombined_ret_x86fre_ro-ro_960de924a5de0e22745ab8334e004c98aa3265d7.esd
ro-ro x86 CombinedN 2514456410 c/Updt/2017/01/14393.0.161119-1705.rs1_refresh_clientcombinedn_ret_x86fre_ro-ro_92307985ddb58ecf7892366af33cbaf612a29d2a.esd
ru-ru x64 CombinedSL 3962057582 d/Updt/2017/01/14393.0.161119-1705.rs1_refresh_clientcombinedsl_ret_x64fre_ru-ru_4d60f81a52e847cf179942fea533a8d99cec20cc.esd
ru-ru x86 CombinedSL 3067982238 d/Updt/2017/01/14393.0.161119-1705.rs1_refresh_clientcombinedsl_ret_x86fre_ru-ru_da6283f36204f27734dbf57efc01a7cbc5a71575.esd
sk-sk x64 Combined 3460380096 c/Updt/2017/01/14393.0.161119-1705.rs1_refresh_clientcombined_ret_x64fre_sk-sk_5d2d444a56f7f5df497aa450a225c66aad3ea6f0.esd
sk-sk x86 Combined 2677918026 c/Updt/2017/01/14393.0.161119-1705.rs1_refresh_clientcombined_ret_x86fre_sk-sk_05db4265343a4c3b8bfac232606997cf9c613fd1.esd
sk-sk x86 CombinedN 2497160834 d/Updt/2017/01/14393.0.161119-1705.rs1_refresh_clientcombinedn_ret_x86fre_sk-sk_131e38bfe2bb11b591606f7dffbffe8cd0a3a0e7.esd
sl-si x86 Combined 2660862736 c/Updt/2017/01/14393.0.161119-1705.rs1_refresh_clientcombined_ret_x86fre_sl-si_0521d323488521001f7e5a68fc04b1767135c1b2.esd
sl-si x86 CombinedN 2507885228 d/Updt/2017/01/14393.0.161119-1705.rs1_refresh_clientcombinedn_ret_x86fre_sl-si_3abc4eeda8c494b1e821cc593cc7701eb2a897ae.esd
sr-latn-rs x64 CombinedSL 3887347600 c/Updt/2017/01/14393.0.161119-1705.rs1_refresh_clientcombinedsl_ret_x64fre_sr-latn-rs_4c8d31a605ef85f5aa6e8753f3ebdaea091c8868.esd
sr-latn-rs x86 CombinedSL 3012671108 c/Updt/2017/01/14393.0.161119-1705.rs1_refresh_clientcombinedsl_ret_x86fre_sr-latn-rs_59f167f5d671691d4ac67b874c37d9aa7b894fac.esd
sv-se x86 Combined 2709355066 c/Updt/2017/01/14393.0.161119-1705.rs1_refresh_clientcombined_ret_x86fre_sv-se_e56e402ec745abf56c7c6642191c8085cce081c0.esd
sv-se x86 CombinedN 2515712546 c/Updt/2017/01/14393.0.161119-1705.rs1_refresh_clientcombinedn_ret_x86fre_sv-se_e34ac11dc73742f5591ba09f29caade9d427d27c.esd
th-th x64 CombinedSL 3861705790 c/Updt/2017/01/14393.0.161119-1705.rs1_refresh_clientcombinedsl_ret_x64fre_th-th_56bf870a0e6e01c8485f1e36ce4811a191fa4f8d.esd
th-th x86 CombinedSL 2997964806 c/Updt/2017/01/14393.0.161119-1705.rs1_refresh_clientcombinedsl_ret_x86fre_th-th_877fdd9522d50864be0805f55870204a2d04971e.esd
tr-tr x64 CombinedSL 3878319345 d/Updt/2017/01/14393.0.161119-1705.rs1_refresh_clientcombinedsl_ret_x64fre_tr-tr_b5dee0d78e100a51b5eb13743a01dd62f0553feb.esd
tr-tr x86 CombinedSL 3029358864 d/Updt/2017/01/14393.0.161119-1705.rs1_refresh_clientcombinedsl_ret_x86fre_tr-tr_690eaaf5debf81b87941f45510c48cc71fcb9818.esd
uk-ua x64 CombinedSL 3884271036 c/Updt/2017/01/14393.0.161119-1705.rs1_refresh_clientcombinedsl_ret_x64fre_uk-ua_f6793a19a2313aa6f9b4be7496424de131b54930.esd
uk-ua x86 CombinedSL 3037602672 c/Updt/2017/01/14393.0.161119-1705.rs1_refresh_clientcombinedsl_ret_x86fre_uk-ua_d7202a3e7449c8104b54f960e3c6b892d9a7b008.esd
zh-cn x86 CombinedChina 3734519786 c/Updt/2017/01/14393.0.161119-1705.rs1_refresh_clientcombinedchina_ret_x86fre_zh-cn_8102f2c428f0e7f592c04583bc317a36d3a2e2eb.esd
zh-tw x64 Combined 3682853756 d/Updt/2017/01/14393.0.161119-1705.rs1_refresh_clientcombined_ret_x64fre_zh-tw_16e5085c430adf7996e14f3dc8f14b669f4b6ed9.esd
zh-tw x86 Combined 2874927180 d/Updt/2017/01/14393.0.161119-1705.rs1_refresh_clientcombined_ret_x86fre_zh-tw_fdc32c2d019b14f8ec6b7962f12aca010606a05b.esd
'@

# Every past Windows 10/11 release Microsoft still serves: the Media Creation Tool catalog each version shipped with.
# All hosted on download.microsoft.com and pointing at official, SHA1-listed ESDs on dl.delivery.mp.microsoft.com.
# (Checked 2026-12: every entry below still downloads, in Hebrew too.)
# 1607 has no catalog on Microsoft's servers any more (it lived on wscont.apps.microsoft.com, which is gone), so its
# surviving ESDs are listed below in $script:Win10_1607Esd instead. 1507 and 1511: Microsoft deleted every ESD (checked 2026-12).
$script:WindowsReleaseArchive = @(
    [PSCustomObject]@{ Os = 'Win11'; Rel = '24H2'; Build = '26100.4349'; Year = '2025'; Cab = 'https://download.microsoft.com/download/8e0c23e7-ddc2-45c4-b7e1-85a808b408ee/Products-Win11-24H2-6B.cab' }
    [PSCustomObject]@{ Os = 'Win11'; Rel = '23H2'; Build = '22631.2861'; Year = '2023'; Cab = 'https://download.microsoft.com/download/6/2/b/62b47bc5-1b28-4bfa-9422-e7a098d326d4/products_win11_20231208.cab' }
    [PSCustomObject]@{ Os = 'Win11'; Rel = '22H2'; Build = '22621.1702'; Year = '2023'; Cab = 'https://download.microsoft.com/download/b/1/9/b19bd7fd-78c4-4f88-8c40-3e52aee143c2/products_win11_20230510.cab.cab' }
    [PSCustomObject]@{ Os = 'Win11'; Rel = '21H2'; Build = '22000.318';  Year = '2021'; Cab = 'https://download.microsoft.com/download/1/b/4/1b4e06e2-767a-4c9a-9899-230fe94ba530/products_Win11_20211115.cab' }
    [PSCustomObject]@{ Os = 'Win10'; Rel = '22H2'; Build = '19045.3803'; Year = '2023'; Cab = 'https://go.microsoft.com/fwlink/?LinkId=841361' }
    [PSCustomObject]@{ Os = 'Win10'; Rel = '21H2'; Build = '19044.1288'; Year = '2021'; Cab = 'https://download.microsoft.com/download/3/9/6/396ae429-afb2-49da-81d8-c16c6782d082/products_Win10_20211115.cab' }
    [PSCustomObject]@{ Os = 'Win10'; Rel = '21H1'; Build = '19043.1288'; Year = '2021'; Cab = 'https://download.microsoft.com/download/8/3/e/83e5badb-90bd-45c0-b868-28ada88230a0/products_win10_20211029.cab' }
    [PSCustomObject]@{ Os = 'Win10'; Rel = '20H2'; Build = '19042.631';  Year = '2020'; Cab = 'https://download.microsoft.com/download/4/3/0/430e9adb-cf08-4b68-9032-eafca8378d42/products_20201119.cab' }
    [PSCustomObject]@{ Os = 'Win10'; Rel = '2004'; Build = '19041.508';  Year = '2020'; Cab = 'https://download.microsoft.com/download/7/4/4/744ccd60-3203-4eea-bfa2-4d04e18a1552/products.cab' }
    [PSCustomObject]@{ Os = 'Win10'; Rel = '1909'; Build = '18363.592';  Year = '2020'; Cab = 'https://download.microsoft.com/download/8/2/b/82b12fa5-cab6-4d37-8167-16630c6151eb/products_20200116.cab' }
    [PSCustomObject]@{ Os = 'Win10'; Rel = '1903'; Build = '18362.356';  Year = '2019'; Cab = 'https://download.microsoft.com/download/4/e/4/4e491657-24c8-4b7d-a8c2-b7e4d28670db/products_20190912.cab' }
    [PSCustomObject]@{ Os = 'Win10'; Rel = '1809'; Build = '17763.379';  Year = '2019'; Cab = 'https://download.microsoft.com/download/8/E/8/8E852CBF-0BCC-454E-BDF5-60443569617C/products_20190314.cab' }
    [PSCustomObject]@{ Os = 'Win10'; Rel = '1803'; Build = '17134.112';  Year = '2018'; Cab = 'https://download.microsoft.com/download/5/C/B/5CB83D2A-2D7E-4129-9AFE-353F8459AA8B/products_20180705.cab' }
    [PSCustomObject]@{ Os = 'Win10'; Rel = '1709'; Build = '16299.125';  Year = '2018'; Cab = 'https://download.microsoft.com/download/3/2/3/323D0F94-95D2-47DE-BB83-1D4AC3331190/products_20180105.cab' }
    [PSCustomObject]@{ Os = 'Win10'; Rel = '1703'; Build = '15063.0';    Year = '2017'; Cab = 'https://download.microsoft.com/download/9/5/4/954415FD-D9D7-4E1F-8161-41B3A4E03D5E/products_20170317.cab' }
    [PSCustomObject]@{ Os = 'Win10'; Rel = '1607'; Build = '14393.447';  Year = '2017'; Cab = $null; Esd = $script:Win10_1607Esd }
)

# Picks the 1607 ESD for a language and architecture: the full multi-edition image first, else the N or
# Single Language image of that language (with a warning). Throws, listing what is left, when there is none.
function Get-EmbeddedEsdEntry {
    param(
        [Parameter(Mandatory)][string]$Table,
        [Parameter(Mandatory)][string]$Language,
        [Parameter(Mandatory)][string]$Architecture,
        [scriptblock]$LogCallback
    )
    $rows = @(($Table -split '\r?\n') | Where-Object { $_.Trim() } | ForEach-Object {
            $c = $_.Trim() -split '\s+'
            [PSCustomObject]@{ Lang = $c[0]; Arch = $c[1]; Kind = $c[2]; Size = [int64]$c[3]; Path = $c[4] }
        })
    $code = Get-MctLanguageCode -Language $Language
    if (-not $code) { $code = 'en-us' }
    $mine = @($rows | Where-Object { $_.Lang -eq $code -and $_.Arch -eq $Architecture })
    $pick = $null
    foreach ($k in 'Combined', 'CombinedChina', 'CombinedN', 'CombinedSL') {
        $pick = $mine | Where-Object { $_.Kind -eq $k } | Select-Object -First 1
        if ($pick) { break }
    }
    if (-not $pick) {
        $left = @($rows | Where-Object { $_.Arch -eq $Architecture } | ForEach-Object { $_.Lang } | Sort-Object -Unique) -join ', '
        throw "Microsoft no longer has Windows 10 1607 ($Architecture) in $Language. Languages still available: $left."
    }
    if ($LogCallback) {
        if ($pick.Kind -eq 'CombinedN') { & $LogCallback "Only the N editions of 1607 are left in $Language (Home N / Pro N / Education N: no Media Player, which can be added later)." 'WARN' }
        if ($pick.Kind -eq 'CombinedSL') { & $LogCallback "Only Home Single Language of 1607 is left in $Language." 'WARN' }
    }
    # The file must come from Microsoft's update server and its name must end in the SHA1 we check after the download.
    if ($pick.Path -notmatch '^[a-z]/Updt/\d{4}/\d{2}/[\w\.\-]+_([0-9a-f]{40})\.esd$') { throw "Unexpected 1607 ESD path: $($pick.Path)" }
    $sha1 = $Matches[1]
    return [PSCustomObject]@{
        FileName     = ($pick.Path -split '/')[-1]
        FilePath     = 'http://fg.ds.b1.download.windowsupdate.com/' + $pick.Path
        Sha1         = $sha1.ToUpperInvariant()
        Size         = $pick.Size
        LanguageCode = $pick.Lang
        Kind         = $pick.Kind
    }
}

function Get-WindowsReleaseLabel {
    param([Parameter(Mandatory)][psobject]$Entry)
    return "$($Entry.Rel) (Build $($Entry.Build) - $($Entry.Year))"
}

function Find-WindowsReleaseArchive {
    # Maps a Release dropdown value ("23H2 (Build ...)", "23H2", "1809") to its archive entry; $null for Latest / unknown.
    param([Parameter(Mandatory)][string]$OsId, [string]$Release)
    if (-not $Release -or $Release -match '^Latest') { return $null }
    $token = ($Release.Trim() -split '[\s(]')[0]
    return $script:WindowsReleaseArchive | Where-Object { $_.Os -eq $OsId -and $_.Rel -eq $token } | Select-Object -First 1
}

function Write-TaskStage {
    # Feeds the friendly progress card in the GUI (no-op when run outside it).
    param([int]$Step, [int]$Total, [string]$En, [string]$He)
    $cb = Get-Variable -Name TechFlexStageCb -ValueOnly -ErrorAction SilentlyContinue
    if ($cb) { & $cb $Step $Total $En $He }
}

function Save-UrlToFile {
    param(
        [Parameter(Mandatory)][string]$Url,
        [Parameter(Mandatory)][string]$Path,
        [string]$Label = 'file',
        [scriptblock]$LogCallback
    )
    $log = {
        param([string]$Msg, [string]$Lvl = 'INFO')
        if ($LogCallback) { & $LogCallback $Msg $Lvl }
    }
    [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
    $partial = "$Path.partial"
    if (Test-Path -LiteralPath $partial) { Remove-Item -LiteralPath $partial -Force -ErrorAction SilentlyContinue }

    $req = [System.Net.HttpWebRequest]::Create($Url)
    $req.UserAgent = 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) TechFlex-Toolkit'
    $req.AllowAutoRedirect = $true
    $req.ReadWriteTimeout = 120000
    $resp = $req.GetResponse()
    $totalBytes = $resp.ContentLength
    $inStream = $resp.GetResponseStream()
    $outStream = [System.IO.File]::Create($partial)
    $ok = $false
    try {
        $buf = New-Object byte[] 1048576
        $readTotal = 0L
        $lastReport = Get-Date
        $lastCard = Get-Date
        $lastLoggedPct = -10
        $progressCb = Get-Variable -Name TechFlexProgressCb -ValueOnly -ErrorAction SilentlyContinue
        if ($Label -eq 'Microsoft catalog') { $progressCb = $null } # tiny file: keep the progress card on the real step
        while (($read = $inStream.Read($buf, 0, $buf.Length)) -gt 0) {
            $outStream.Write($buf, 0, $read)
            $readTotal += $read
            if ($progressCb -and ((Get-Date) - $lastCard).TotalMilliseconds -ge 500) {
                & $progressCb $Label $readTotal $totalBytes
                $lastCard = Get-Date
            }
            $pctNow = if ($totalBytes -gt 0) { [math]::Floor(($readTotal / $totalBytes) * 100) } else { 0 }
            # With the GUI progress card the log only needs a line every 10%; without it, every 3 seconds.
            $due = if ($progressCb -and $totalBytes -gt 0) { $pctNow -ge ($lastLoggedPct + 10) } else { ((Get-Date) - $lastReport).TotalSeconds -ge 3 }
            if ($due) {
                $lastLoggedPct = $pctNow - ($pctNow % 10)
                $mb = [math]::Round($readTotal / 1MB, 1)
                if ($totalBytes -gt 0) {
                    $pct = [math]::Round(($readTotal / $totalBytes) * 100, 1)
                    $totMb = [math]::Round($totalBytes / 1MB, 0)
                    & $log "  Downloading ${Label}: $mb MB / $totMb MB ($pct%)" 'INFO'
                } else {
                    & $log "  Downloading ${Label}: $mb MB..." 'INFO'
                }
                $lastReport = Get-Date
            }
        }
        if ($progressCb) { & $progressCb $Label $readTotal $totalBytes }
        if ($totalBytes -gt 0 -and $readTotal -ne $totalBytes) {
            throw "Download of $Label was cut short ($readTotal of $totalBytes bytes)."
        }
        $ok = $true
    }
    finally {
        $outStream.Close()
        $inStream.Close()
        $resp.Close()
        if (-not $ok -and (Test-Path -LiteralPath $partial)) {
            Remove-Item -LiteralPath $partial -Force -ErrorAction SilentlyContinue
        }
    }
    Move-Item -LiteralPath $partial -Destination $Path -Force
    return $Path
}

function Get-MctLanguageCode {
    param([string]$Language)
    switch -Regex ($Language) {
        '^English International' { return 'en-gb' }
        '^English'               { return 'en-us' }
        '^Hebrew'                { return 'he-il' }
        '^[a-z]{2}-[a-z]{2}'     { return $Language.ToLowerInvariant() }
        default                  { return $null }
    }
}

function Get-MctEsdEntry {
    param(
        [Parameter(Mandatory)][string]$FidoWin,
        [Parameter(Mandatory)][string]$Language,
        [Parameter(Mandatory)][string]$Architecture,
        [Parameter(Mandatory)][string]$WorkDir,
        [string]$CatalogUrl,
        [scriptblock]$LogCallback
    )
    $catUrl = if ($CatalogUrl) { $CatalogUrl } else { $script:MctCatalogUrls[$FidoWin] }
    if (-not $catUrl) { return $null }
    $cab = Join-Path $WorkDir 'products.cab'
    $xmlPath = Join-Path $WorkDir 'products.xml'
    Save-UrlToFile -Url $catUrl -Path $cab -Label 'Microsoft catalog' | Out-Null
    if (Test-Path -LiteralPath $xmlPath) { Remove-Item -LiteralPath $xmlPath -Force }
    $head = [System.IO.File]::ReadAllBytes($cab) | Select-Object -First 4
    if ([System.Text.Encoding]::ASCII.GetString([byte[]]$head) -eq 'MSCF') { & expand.exe "$cab" -F:products.xml "$xmlPath" | Out-Null } else { Copy-Item -LiteralPath $cab -Destination $xmlPath -Force }
    if (-not (Test-Path -LiteralPath $xmlPath)) { throw 'Could not extract products.xml from the Microsoft catalog.' }
    [xml]$x = [System.IO.File]::ReadAllText($xmlPath)
    $files = @($x.SelectNodes('//File'))

    $code = Get-MctLanguageCode -Language $Language
    $byLang = @($files | Where-Object { $code -and $_.LanguageCode -eq $code })
    if ($byLang.Count -eq 0) { $byLang = @($files | Where-Object { $_.Language -like "$Language*" }) }
    if ($byLang.Count -eq 0) {
        if ($LogCallback) { & $LogCallback "Language '$Language' is not in Microsoft's catalog; using English (United States)." 'WARN' }
        $byLang = @($files | Where-Object { $_.LanguageCode -eq 'en-us' })
    }
    # The consumer (retail) ESD holds Home / Pro / Education / Pro for Workstations.
    # (1703 calls it CLIENTCombined; CombinedSL / N variants are single-language or media-less builds.)
    $arch = @($byLang | Where-Object { $_.Architecture -eq $Architecture })
    $pick = $arch | Where-Object { $_.FileName -match 'CLIENTCONSUMER' } | Select-Object -First 1
    if (-not $pick) { $pick = $arch | Where-Object { $_.FileName -match 'CLIENTCombined_RET' } | Select-Object -First 1 }
    return $pick
}

function Get-EsdEditionIds {
    param([string]$Edition)
    switch -Regex ($Edition) {
        'Workstation' { return @('ProfessionalWorkstation') }
        'Education'   { return @('Education') }
        'Home$'       { return @('Core') }
        'Pro$'        { return @('Professional') }
        default       { return @('Core', 'Professional', 'Education') }
    }
}

function New-IsoFromFolder {
    param(
        [Parameter(Mandatory)][string]$SourceDir,
        [Parameter(Mandatory)][string]$OutputIsoPath,
        [string]$VolumeName = 'TECHFLEX_CUSTOM',
        [scriptblock]$LogCallback
    )
    $log = {
        param([string]$Msg, [string]$Lvl = 'INFO')
        if ($LogCallback) { & $LogCallback $Msg $Lvl }
    }
    if (Test-Path -LiteralPath $OutputIsoPath) { Remove-Item -LiteralPath $OutputIsoPath -Force }

    $oscdimg = Get-ChildItem -Path "${env:ProgramFiles(x86)}\Windows Kits" -Filter 'oscdimg.exe' -Recurse -ErrorAction SilentlyContinue | Select-Object -First 1
    $efiBoot = Join-Path $SourceDir 'efi\microsoft\boot\efisys.bin'
    $biosBoot = Join-Path $SourceDir 'boot\etfsboot.com'

    if ($oscdimg) {
        & $log "Building bootable ISO via oscdimg.exe -> $OutputIsoPath" 'INFO'
        $bootArg = if ((Test-Path $biosBoot) -and (Test-Path $efiBoot)) { "-bootdata:2#p0,e,b`"$biosBoot`"#pEF,e,b`"$efiBoot`"" } elseif (Test-Path $efiBoot) { "-b`"$efiBoot`"" } else { '' }
        $proc = Start-Process -FilePath $oscdimg.FullName -ArgumentList "-m -o -u2 -udfver102 -l$VolumeName $bootArg `"$SourceDir`" `"$OutputIsoPath`"" -Wait -PassThru -NoNewWindow
        if ($proc.ExitCode -ne 0) { throw "oscdimg.exe exited with code $($proc.ExitCode)" }
        return $OutputIsoPath
    }

    & $log "Building bootable ISO via native Windows IMAPI2 -> $OutputIsoPath" 'INFO'
    $fsi = New-Object -ComObject IMAPI2FS.MsftFileSystemImage
    $fsi.FileSystemsToCreate = 4 # UDF
    $fsi.VolumeName = $VolumeName
    $fsi.FreeMediaBlocks = 0

    $bootStream = $null
    $bootFile = if (Test-Path $efiBoot) { $efiBoot } elseif (Test-Path $biosBoot) { $biosBoot } else { $null }
    if ($bootFile) {
        $bootStream = New-Object -ComObject ADODB.Stream
        $bootStream.Type = 1
        $bootStream.Open()
        $bootStream.LoadFromFile($bootFile)
        $bootOpts = New-Object -ComObject IMAPI2FS.BootOptions
        $bootOpts.AssignBootImage($bootStream)
        $bootOpts.PlatformId = if ($bootFile -eq $efiBoot) { 0xEF } else { 0 }
        $bootOpts.Emulation = 0
        $fsi.BootImageOptions = $bootOpts
    }

    $fsi.Root.AddTree($SourceDir, $false)
    $result = $fsi.CreateResultImage()
    $inStm = $result.ImageStream
    $outFs = [System.IO.File]::Create($OutputIsoPath)
    $pcbRead = [System.Runtime.InteropServices.Marshal]::AllocCoTaskMem(4)
    try {
        $buf = New-Object byte[] 65536
        while ($true) {
            $inStm.Read($buf, $buf.Length, $pcbRead)
            $bytesRead = [System.Runtime.InteropServices.Marshal]::ReadInt32($pcbRead)
            if ($bytesRead -le 0) { break }
            $outFs.Write($buf, 0, $bytesRead)
        }
    }
    finally {
        [System.Runtime.InteropServices.Marshal]::FreeCoTaskMem($pcbRead)
        $outFs.Close()
        if ($inStm) { [System.Runtime.InteropServices.Marshal]::ReleaseComObject($inStm) | Out-Null }
        if ($bootStream) { try { $bootStream.Close() } catch { } }
    }
    return $OutputIsoPath
}

function Invoke-WindowsEsdToIso {
    # Same path Microsoft's Media Creation Tool takes: download the official ESD, then turn it into ISO media.
    param(
        [Parameter(Mandatory)][psobject]$CatalogItem,
        [string]$Edition = 'Home/Pro/Edu (Multi-Edition)',
        [string]$Language = 'English',
        [string]$Architecture = 'x64',
        [Parameter(Mandatory)][string]$OutDir,
        [psobject]$ArchiveEntry,
        [scriptblock]$LogCallback
    )
    $log = {
        param([string]$Msg, [string]$Lvl = 'INFO')
        if ($LogCallback) { & $LogCallback $Msg $Lvl }
    }

    $work = Join-Path $OutDir '_esd_work'
    New-Item -ItemType Directory -Path $work -Force | Out-Null

    $catUrl = if ($ArchiveEntry) { $ArchiveEntry.Cab } else { $null }
    $what = if ($ArchiveEntry) { "$($CatalogItem.Id -replace 'Win', 'Windows ') $($ArchiveEntry.Rel)" } else { $CatalogItem.Name }
    Write-TaskStage 1 5 "Finding $what at Microsoft" "מאתר את $what אצל מייקרוסופט"
    & $log "Reading Microsoft's Media Creation Tool catalog for $what..." 'INFO'
    $entry = if ($ArchiveEntry -and $ArchiveEntry.Esd) {
        Get-EmbeddedEsdEntry -Table $ArchiveEntry.Esd -Language $Language -Architecture $Architecture -LogCallback $LogCallback
    }
    else { Get-MctEsdEntry -FidoWin $CatalogItem.FidoWin -Language $Language -Architecture $Architecture -WorkDir $work -CatalogUrl $catUrl -LogCallback $LogCallback }
    if (-not $entry) { throw "Microsoft's catalog has no $Architecture image for $($CatalogItem.Name) in $Language." }

    # DISM (needed to turn the ESD into an ISO) only runs elevated: say so now, not after a 4 GB download.
    $isAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
    if (-not $isAdmin) { Remove-Item -LiteralPath $work -Recurse -Force -ErrorAction SilentlyContinue; throw 'Building a Windows ISO needs administrator rights. Close TechFlex and open it again as administrator.' }

    $build = ($entry.FileName -split '\.')[0..1] -join '.'
    $esdPath = Join-Path $OutDir $entry.FileName
    $haveEsd = (Test-Path -LiteralPath $esdPath) -and ((Get-FileHash -LiteralPath $esdPath -Algorithm SHA1).Hash -eq $entry.Sha1)
    if ($haveEsd) {
        & $log "Reusing verified ESD already on disk: $esdPath" 'OK'
    } else {
        Write-TaskStage 2 5 "Downloading Windows from Microsoft" "מוריד את Windows מהשרתים של מייקרוסופט"
        & $log "Downloading official Microsoft ESD (build $build, $([math]::Round([int64]$entry.Size / 1GB, 2)) GB) from $(([uri]$entry.FilePath).Host)..." 'INFO'
        Save-UrlToFile -Url $entry.FilePath -Path $esdPath -Label 'Windows ESD' -LogCallback $LogCallback | Out-Null
        Write-TaskStage 3 5 'Checking the download is complete and genuine' 'בודק שההורדה שלמה ומקורית'
        & $log 'Verifying SHA1 checksum against Microsoft catalog...' 'INFO'
        $hash = (Get-FileHash -LiteralPath $esdPath -Algorithm SHA1).Hash
        if ($hash -ne $entry.Sha1) {
            Remove-Item -LiteralPath $esdPath -Force -ErrorAction SilentlyContinue
            throw "ESD checksum mismatch (got $hash, expected $($entry.Sha1)). The download was corrupted; please try again."
        }
        & $log 'Checksum OK.' 'OK'
    }

    $media = Join-Path $work 'media'
    if (Test-Path -LiteralPath $media) { Remove-Item -LiteralPath $media -Recurse -Force }
    New-Item -ItemType Directory -Path $media -Force | Out-Null

    try {
        $images = @(Get-WindowsImage -ImagePath $esdPath -ErrorAction Stop)
        $setupMedia = $images | Where-Object { $_.ImageName -match 'Setup Media' } | Select-Object -First 1
        $pe = $images | Where-Object { $_.ImageName -match 'Windows PE' } | Select-Object -First 1
        $setup = $images | Where-Object { $_.ImageName -match 'Windows Setup' -and $_.ImageName -notmatch 'Media' } | Select-Object -First 1
        if (-not $setupMedia -or -not $pe -or -not $setup) { throw 'Unexpected ESD layout (setup media / WinPE / setup images not found).' }

        Write-TaskStage 4 5 'Preparing the Windows setup files (several minutes)' 'מכין את קבצי ההתקנה של Windows (כמה דקות)'
        & $log 'Extracting Windows setup files from ESD...' 'INFO'
        Expand-WindowsImage -ImagePath $esdPath -Index $setupMedia.ImageIndex -ApplyPath $media -ErrorAction Stop | Out-Null

        $bootWim = Join-Path $media 'sources\boot.wim'
        & $log 'Building sources\boot.wim (WinPE + Windows Setup)...' 'INFO'
        Export-WindowsImage -SourceImagePath $esdPath -SourceIndex $pe.ImageIndex -DestinationImagePath $bootWim -CompressionType max -ErrorAction Stop | Out-Null
        Export-WindowsImage -SourceImagePath $esdPath -SourceIndex $setup.ImageIndex -DestinationImagePath $bootWim -CompressionType max -Setbootable -ErrorAction Stop | Out-Null

        $wanted = Get-EsdEditionIds -Edition $Edition
        $installWim = Join-Path $media 'sources\install.wim'
        $exported = 0
        foreach ($ed in $wanted) {
            $match = $null
            foreach ($img in ($images | Where-Object { $_.ImageIndex -notin @($setupMedia.ImageIndex, $pe.ImageIndex, $setup.ImageIndex) })) {
                $info = Get-WindowsImage -ImagePath $esdPath -Index $img.ImageIndex -ErrorAction SilentlyContinue
                if ($info -and $info.EditionId -eq $ed) { $match = $info; break }
            }
            if (-not $match) { & $log "Edition '$ed' not found in this ESD, skipping." 'WARN'; continue }
            & $log "Adding edition '$($match.ImageName)' to install.wim (this step takes several minutes)..." 'INFO'
            Export-WindowsImage -SourceImagePath $esdPath -SourceIndex $match.ImageIndex -DestinationImagePath $installWim -CompressionType max -ErrorAction Stop | Out-Null
            $exported++
        }
        if ($exported -eq 0) {
            # e.g. Pro for Workstations is not shipped in every language: give the customer Pro (a Workstations key upgrades it).
            $fallback = $images | Where-Object { $_.ImageIndex -notin @($setupMedia.ImageIndex, $pe.ImageIndex, $setup.ImageIndex) } |
                ForEach-Object { Get-WindowsImage -ImagePath $esdPath -Index $_.ImageIndex -ErrorAction SilentlyContinue } |
                Where-Object { $_.EditionId -in @('Professional', 'Core', 'Education', 'ProfessionalN', 'CoreN', 'EducationN', 'CoreSingleLanguage', 'CoreCountrySpecific') }
            if (-not $fallback) { throw "None of the requested editions ($($wanted -join ', ')) exist in the ESD." }
            & $log "This language has no '$Edition' image; adding Home / Pro / Education instead (a Pro for Workstations key upgrades Pro after setup)." 'WARN'
            foreach ($f in $fallback) {
                Export-WindowsImage -SourceImagePath $esdPath -SourceIndex $f.ImageIndex -DestinationImagePath $installWim -CompressionType max -ErrorAction Stop | Out-Null
            }
        }

        $fileName = "$($CatalogItem.Id)-$build-$Language-$Architecture.iso" -replace '[^A-Za-z0-9\.\-_]', '_'
        $isoPath = Join-Path $OutDir $fileName
        $label = ("$($CatalogItem.Id)_$Architecture" -replace '[^A-Za-z0-9_]', '').ToUpperInvariant()
        Write-TaskStage 5 5 'Creating the ISO file' 'יוצר את קובץ ה-ISO'
        New-IsoFromFolder -SourceDir $media -OutputIsoPath $isoPath -VolumeName $label -LogCallback $LogCallback | Out-Null
        & $log "ISO built successfully: $isoPath" 'OK'
        Remove-Item -LiteralPath $esdPath -Force -ErrorAction SilentlyContinue
        return $isoPath
    }
    finally {
        if (Test-Path -LiteralPath $work) { Remove-Item -LiteralPath $work -Recurse -Force -ErrorAction SilentlyContinue }
    }
}

function Get-WindowsIsoReleases {
    param([Parameter(Mandatory)][string]$OsId)
    switch ($OsId) {
        { $_ -in 'Win11', 'Win10' } {
            $archived = @($script:WindowsReleaseArchive | Where-Object { $_.Os -eq $OsId } | ForEach-Object { Get-WindowsReleaseLabel $_ })
            return @('Latest (Microsoft Official Current)') + $archived
        }
        'Win81' { return @('Latest (8.1 Update 3 - Build 9600)') }
        default { return @('Evaluation (180-Day ISO)') }
    }
}

function Get-WindowsIsoEditions {
    param([Parameter(Mandatory)][string]$OsId)
    switch ($OsId) {
        'Win11' { return @('Home/Pro/Edu (Multi-Edition)', 'Windows 11 Home', 'Windows 11 Pro', 'Windows 11 Pro for Workstations', 'Windows 11 Education') }
        'Win10' { return @('Home/Pro/Edu (Multi-Edition)', 'Windows 10 Home', 'Windows 10 Pro', 'Windows 10 Pro for Workstations', 'Windows 10 Education') }
        'Win81' { return @('Windows 8.1 (Home / Pro)') }
        default { return @('Standard / Datacenter (Desktop Experience + Core)') }
    }
}

function Get-FidoLiveReleases {
    param(
        [Parameter(Mandatory)][string]$FidoWin,
        [Parameter(Mandatory)][string]$WorkDir,
        [scriptblock]$LogCallback
    )
    $fidoPath = Get-FidoScriptPath -WorkDir $WorkDir -LogCallback $LogCallback
    $psi = [System.Diagnostics.ProcessStartInfo]::new()
    $psi.FileName = 'powershell.exe'
    $psi.Arguments = "-NoProfile -ExecutionPolicy Bypass -File `"$fidoPath`" -Win $FidoWin -Rel List"
    $psi.RedirectStandardOutput = $true
    $psi.RedirectStandardError = $true
    $psi.UseShellExecute = $false
    $psi.CreateNoWindow = $true
    $proc = [System.Diagnostics.Process]::Start($psi)
    $stdout = $proc.StandardOutput.ReadToEnd()
    $proc.WaitForExit()
    $rels = @($stdout -split "`r?`n" | ForEach-Object { ($_ -replace '^\s*-\s*', '').Trim() } | Where-Object { $_ -and $_ -notmatch '^Please|^Reading|^Available|^http' })
    $osId = if ($FidoWin -eq '11') { 'Win11' } elseif ($FidoWin -eq '10') { 'Win10' } else { '' }
    $known = @($script:WindowsReleaseArchive | Where-Object { $_.Os -eq $osId } | ForEach-Object { $_.Rel })
    $extra = @($rels | Where-Object { ($_ -split '[\s(]')[0] -notin $known })
    return @(Get-WindowsIsoReleases -OsId $(if ($osId) { $osId } else { 'Win81' })) + $extra
}

function Get-ConnectedUsbDrives {
    param([switch]$IncludeFixedUsb)
    $list = @()
    try {
        $usbDisks = @(Get-Disk -ErrorAction SilentlyContinue | Where-Object {
            -not $_.IsBoot -and -not $_.IsSystem -and $_.Size -gt 1GB -and (
                $_.BusType -eq 'USB' -or ($IncludeFixedUsb -and $_.BusType -in @('USB', 'UAS'))
            )
        })
        foreach ($d in $usbDisks) {
            $sizeGb = [math]::Round($d.Size / 1GB, 1)
            $letters = @(Get-Partition -DiskNumber $d.Number -ErrorAction SilentlyContinue | Where-Object { $_.DriveLetter } | Select-Object -ExpandProperty DriveLetter)
            $letterStr = if ($letters.Count -gt 0) { ($letters | ForEach-Object { "${_}:" }) -join ', ' } else { 'Unallocated' }
            $kindTag = if ($d.Size -gt 128GB -or $d.BusType -eq 'UAS') { ' [USB-HDD]' } else { '' }
            if (-not $IncludeFixedUsb -and $d.Size -gt 256GB -and $d.BusType -ne 'USB') { continue }
            $list += [PSCustomObject]@{
                DiskNumber   = $d.Number
                FriendlyName = $d.FriendlyName
                SizeGB       = $sizeGb
                DriveLetters = $letterStr
                Display      = "Disk #$($d.Number) - $($d.FriendlyName) ($sizeGb GB) [$letterStr]$kindTag"
            }
        }
    }
    catch { }
    return @($list)
}

function Get-RufusToolsCacheDir {
    param([string]$PreferredDir = '')
    if ($PreferredDir -and (Test-Path -LiteralPath $PreferredDir)) { return $PreferredDir }
    $localTools = Join-Path $env:LOCALAPPDATA 'TechFlex-Toolkit\tools'
    if (-not (Test-Path -LiteralPath $localTools)) {
        New-Item -ItemType Directory -Path $localTools -Force | Out-Null
    }
    return $localTools
}

function Test-RufusAkeoSignature {
    param([Parameter(Mandatory)][string]$FilePath)
    if (-not (Test-Path -LiteralPath $FilePath)) { return $false }
    try {
        $sig = Get-AuthenticodeSignature -LiteralPath $FilePath -ErrorAction Stop
        return ($sig.Status -eq 'Valid' -and $sig.SignerCertificate.Subject -match '^CN=Akeo Consulting,')
    } catch { return $false }
}

function Get-RufusEngineExe {
    [CmdletBinding()]
    param(
        [string]$ToolsDir = '',
        [bool]$AllowDownload = $true,
        [scriptblock]$LogCallback
    )
    $log = { param([string]$m, [string]$l = 'INFO') if ($LogCallback) { & $LogCallback $m $l } }
    $cacheDir = Get-RufusToolsCacheDir -PreferredDir $ToolsDir

    $searchDirs = @(
        $cacheDir,
        (Join-Path $env:LOCALAPPDATA 'TechFlex-Toolkit\tools'),
        (Join-Path $env:USERPROFILE 'Downloads\Programs'),
        (Join-Path $env:USERPROFILE 'Downloads')
    ) | Where-Object { $_ -and (Test-Path -LiteralPath $_) } | Select-Object -Unique

    foreach ($dir in $searchDirs) {
        $cands = @(Get-ChildItem -LiteralPath $dir -Filter 'rufus*.exe' -File -ErrorAction SilentlyContinue | Sort-Object Name -Descending)
        foreach ($cand in $cands) {
            if (Test-RufusAkeoSignature -FilePath $cand.FullName) {
                $ver = $cand.VersionInfo.FileVersion
                return [PSCustomObject]@{
                    ExePath  = $cand.FullName
                    Version  = $ver
                    SignedBy = 'Akeo Consulting (Valid)'
                    Source   = 'Local'
                }
            }
        }
    }

    if (-not $AllowDownload) { return $null }

    & $log 'Downloading official signed Rufus portable engine (rufus.ie / pbatard/rufus)...' 'INFO'
    [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
    $dlUrl = 'https://github.com/pbatard/rufus/releases/download/v4.16/rufus-4.16p.exe'
    $dlName = 'rufus-4.16p.exe'
    try {
        $rel = Invoke-RestMethod 'https://api.github.com/repos/pbatard/rufus/releases/latest' -Headers @{ 'User-Agent' = 'TechFlex-Toolkit' } -TimeoutSec 10
        $asset = $rel.assets | Where-Object { $_.name -match '^rufus-[0-9\.]+p\.exe$' } | Select-Object -First 1
        if ($asset -and $asset.browser_download_url) {
            $dlUrl = $asset.browser_download_url
            $dlName = $asset.name
        }
    } catch { }

    $destExe = Join-Path $cacheDir $dlName
    Save-UrlToFile -Url $dlUrl -Path $destExe -Label 'Rufus Engine' -LogCallback $LogCallback | Out-Null
    if (-not (Test-RufusAkeoSignature -FilePath $destExe)) {
        Remove-Item -LiteralPath $destExe -Force -ErrorAction SilentlyContinue
        throw "Downloaded Rufus executable failed Akeo Consulting signature check."
    }
    $fi = Get-Item -LiteralPath $destExe
    & $log "Rufus $($fi.VersionInfo.FileVersion) verified (CN=Akeo Consulting) -> $destExe" 'OK'
    return [PSCustomObject]@{
        ExePath  = $destExe
        Version  = $fi.VersionInfo.FileVersion
        SignedBy = 'Akeo Consulting (Valid)'
        Source   = 'rufus.ie'
    }
}

function Get-RufusUefiNtfsImage {
    [CmdletBinding()]
    param(
        [string]$ToolsDir = '',
        [scriptblock]$LogCallback
    )
    $cacheDir = Get-RufusToolsCacheDir -PreferredDir $ToolsDir
    $imgPath = Join-Path $cacheDir 'uefi-ntfs.img'
    $altPath = Join-Path $env:LOCALAPPDATA 'TechFlex-Toolkit\tools\uefi-ntfs.img'
    foreach ($p in @($imgPath, $altPath)) {
        if ((Test-Path -LiteralPath $p) -and ((Get-Item -LiteralPath $p).Length -eq 1048576)) {
            return $p
        }
    }
    if ($LogCallback) { & $LogCallback 'Fetching Rufus UEFI:NTFS bootloader image (uefi-ntfs.img)...' 'INFO' }
    [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
    Save-UrlToFile -Url 'https://github.com/pbatard/rufus/raw/master/res/uefi/uefi-ntfs.img' -Path $imgPath -Label 'Rufus UEFI:NTFS' -LogCallback $LogCallback | Out-Null
    $bytes = [System.IO.File]::ReadAllBytes($imgPath)
    if ($bytes.Length -lt 524288 -or $bytes[510] -ne 0x55 -or $bytes[511] -ne 0xAA) {
        Remove-Item -LiteralPath $imgPath -Force -ErrorAction SilentlyContinue
        throw 'Downloaded uefi-ntfs.img is invalid (missing FAT boot sector signature).'
    }
    return $imgPath
}

function Write-RufusUefiNtfsPartition {
    param(
        [Parameter(Mandatory)][int]$DiskNumber,
        [Parameter(Mandatory)][int]$PartitionNumber,
        [Parameter(Mandatory)][string]$ImagePath,
        [bool]$HideDriveLetter = $true,
        [scriptblock]$LogCallback
    )
    if (-not ('TechFlexRufus.RawVolumeWriter' -as [type])) {
        Add-Type -TypeDefinition @'
using System;
using System.IO;
using System.Runtime.InteropServices;
using Microsoft.Win32.SafeHandles;

namespace TechFlexRufus
{
    public static class RawVolumeWriter
    {
        [DllImport("kernel32.dll", SetLastError = true, CharSet = CharSet.Unicode)]
        static extern SafeFileHandle CreateFile(string lpFileName, uint dwDesiredAccess, uint dwShareMode, IntPtr lpSecurityAttributes, uint dwCreationDisposition, uint dwFlagsAndAttributes, IntPtr hTemplateFile);

        [DllImport("kernel32.dll", SetLastError = true)]
        static extern bool DeviceIoControl(SafeFileHandle hDevice, uint dwIoControlCode, IntPtr lpInBuffer, uint nInBufferSize, IntPtr lpOutBuffer, uint nOutBufferSize, out uint lpBytesReturned, IntPtr lpOverlapped);

        [DllImport("kernel32.dll", SetLastError = true)]
        static extern bool WriteFile(SafeFileHandle hFile, byte[] lpBuffer, uint nNumberOfBytesToWrite, out uint lpNumberOfBytesWritten, IntPtr lpOverlapped);

        public static void WriteImageToVolume(string volumePath, byte[] data)
        {
            const uint GENERIC_READ = 0x80000000;
            const uint GENERIC_WRITE = 0x40000000;
            const uint FILE_SHARE_READ = 1;
            const uint FILE_SHARE_WRITE = 2;
            const uint OPEN_EXISTING = 3;
            const uint FSCTL_LOCK_VOLUME = 0x00090018;
            const uint FSCTL_DISMOUNT_VOLUME = 0x00090020;

            using (SafeFileHandle h = CreateFile(volumePath, GENERIC_READ | GENERIC_WRITE, FILE_SHARE_READ | FILE_SHARE_WRITE, IntPtr.Zero, OPEN_EXISTING, 0x80000000u, IntPtr.Zero))
            {
                if (h.IsInvalid) throw new IOException("CreateFile failed on " + volumePath + ": Win32 " + Marshal.GetLastWin32Error());
                uint dummy;
                DeviceIoControl(h, FSCTL_LOCK_VOLUME, IntPtr.Zero, 0, IntPtr.Zero, 0, out dummy, IntPtr.Zero);
                DeviceIoControl(h, FSCTL_DISMOUNT_VOLUME, IntPtr.Zero, 0, IntPtr.Zero, 0, out dummy, IntPtr.Zero);
                uint written;
                if (!WriteFile(h, data, (uint)data.Length, out written, IntPtr.Zero) || written != data.Length)
                {
                    throw new IOException("WriteFile failed on " + volumePath + ": Win32 " + Marshal.GetLastWin32Error());
                }
            }
        }
    }
}
'@ -Language CSharp
    }

    $part = Get-Partition -DiskNumber $DiskNumber -PartitionNumber $PartitionNumber -ErrorAction Stop
    $vol = $part | Get-Volume -ErrorAction SilentlyContinue
    $volGuid = $null
    if ($vol -and $vol.UniqueId) { $volGuid = $vol.UniqueId.TrimEnd('\') }
    elseif ($part.AccessPaths -and $part.AccessPaths.Count -gt 0) {
        $volGuid = ($part.AccessPaths | Where-Object { $_ -like '\\?\Volume*' } | Select-Object -First 1).TrimEnd('\')
    }
    if (-not $volGuid -and $part.DriveLetter) { $volGuid = "\\.\$($part.DriveLetter):" }
    if (-not $volGuid) { throw 'Could not resolve volume handle for UEFI:NTFS partition.' }

    $bytes = [System.IO.File]::ReadAllBytes($ImagePath)
    [TechFlexRufus.RawVolumeWriter]::WriteImageToVolume($volGuid, $bytes)
    if ($LogCallback) { & $LogCallback "Wrote Rufus UEFI:NTFS bootloader ($($bytes.Length / 1KB) KB) to Disk #$DiskNumber Partition #$PartitionNumber." 'OK' }

    if ($HideDriveLetter -and $part.DriveLetter) {
        try {
            Remove-PartitionAccessPath -DiskNumber $DiskNumber -PartitionNumber $PartitionNumber -AccessPath "$($part.DriveLetter):\" -ErrorAction SilentlyContinue
            if ($LogCallback) { & $LogCallback "Hid UEFI_NTFS drive letter $($part.DriveLetter): (prevents Windows write-protection popup)." 'INFO' }
        } catch { }
    }
}

function Start-RufusPreconfiguredGui {
    [CmdletBinding()]
    param(
        [string]$IsoPath = '',
        [string]$FileSystem = 'NTFS',
        [string]$Locale = 'en-US',
        [bool]$IncludeFixedUsb = $false,
        [string]$ToolsDir = '',
        [scriptblock]$LogCallback
    )
    $log = { param([string]$m, [string]$l = 'INFO') if ($LogCallback) { & $LogCallback $m $l } }
    $info = Get-RufusEngineExe -ToolsDir $ToolsDir -AllowDownload $true -LogCallback $LogCallback
    if (-not $info -or -not (Test-Path -LiteralPath $info.ExePath)) {
        throw 'Could not locate or download Rufus executable.'
    }

    $sessionDir = Join-Path $env:LOCALAPPDATA 'TechFlex-Toolkit\tools\rufus-session'
    if (-not (Test-Path -LiteralPath $sessionDir)) { New-Item -ItemType Directory -Path $sessionDir -Force | Out-Null }
    $portableExe = Join-Path $sessionDir 'rufus-enginep.exe'
    Copy-Item -LiteralPath $info.ExePath -Destination $portableExe -Force

    # Configure portable rufus.ini pre-tuned for TechFlex workflows (no update prompts, advanced options unlocked)
    $iniText = @"
CheckForUpdates = 0
DisableFileIndexing = 0
EnableAdvancedBootOptions = 1
EnableAdvancedFormatOptions = 1
PreserveTimestamps = 1
IgnoreBootMarker = 0
UseGenericIcon = 0
VerboseUpdateCheck = 0
"@
    [System.IO.File]::WriteAllText((Join-Path $sessionDir 'rufus.ini'), $iniText, [System.Text.UTF8Encoding]::new($false))

    $argList = [System.Collections.Generic.List[string]]::new()
    if ($IncludeFixedUsb) { [void]$argList.Add('-x') }
    $fsClean = switch -Regex ($FileSystem) {
        'NTFS|Auto' { 'NTFS' }
        'FAT32'     { 'FAT32' }
        'exFAT'     { 'exFAT' }
        default     { '' }
    }
    if ($fsClean) { [void]$argList.Add("-f $fsClean") }
    if ($Locale) { [void]$argList.Add("-l $Locale") }
    if ($IsoPath -and (Test-Path -LiteralPath $IsoPath)) { [void]$argList.Add("-i `"$IsoPath`"") }

    $argStr = $argList -join ' '
    & $log "Launching signed Rufus $($info.Version) Engine ($($info.SignedBy)) $argStr" 'OK'
    Start-Process -FilePath $portableExe -ArgumentList $argStr
    return $info
}

function Get-FidoScriptPath {
    param(
        [Parameter(Mandatory)][string]$WorkDir,
        [scriptblock]$LogCallback
    )
    if (-not (Test-Path -LiteralPath $WorkDir)) {
        New-Item -ItemType Directory -Path $WorkDir -Force | Out-Null
    }
    $fidoPath = Join-Path $WorkDir 'Fido.ps1'
    $fresh = (Test-Path -LiteralPath $fidoPath) -and ((Get-Item -LiteralPath $fidoPath).LastWriteTime -gt (Get-Date).AddDays(-14))
    if (-not $fresh) {
        if ($LogCallback) { & $LogCallback 'Downloading Fido.ps1 (official Rufus Microsoft ISO fetcher)...' 'INFO' }
        [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
        $t = (Invoke-WebRequest -Uri 'https://raw.githubusercontent.com/pbatard/Fido/master/Fido.ps1' -UseBasicParsing).Content
        [System.IO.File]::WriteAllText($fidoPath, ($t -replace "(?<!`r)`n", "`r`n"), [System.Text.UTF8Encoding]::new($false))
    }
    # Runs only when signed by Akeo Consulting (Pete Batard, the Rufus/Fido author). Checked on every use, cached copy too.
    $sig = Get-AuthenticodeSignature -LiteralPath $fidoPath
    if ($sig.Status -ne 'Valid' -or $sig.SignerCertificate.Subject -notmatch '^CN=Akeo Consulting,') {
        Remove-Item -LiteralPath $fidoPath -Force -ErrorAction SilentlyContinue
        throw "Fido.ps1 is not signed by Akeo Consulting ($($sig.Status)). Not running it."
    }
    return $fidoPath
}

function Invoke-DownloadWindowsIso {
    param(
        [Parameter(Mandatory)][psobject]$CatalogItem,
        [string]$Release = 'Latest',
        [string]$Edition = 'Home/Pro/Edu (Multi-Edition)',
        [string]$Language = 'English',
        [string]$Architecture = 'x64',
        [Parameter(Mandatory)][string]$OutDir,
        [scriptblock]$LogCallback
    )

    $log = {
        param([string]$Msg, [string]$Lvl = 'INFO')
        if ($LogCallback) { & $LogCallback $Msg $Lvl }
    }

    if (-not (Test-Path -LiteralPath $OutDir)) {
        New-Item -ItemType Directory -Path $OutDir -Force | Out-Null
    }

    if ($CatalogItem.Engine -eq 'EvalCenter') {
        if ($Language -notmatch '^English') {
            & $log 'Windows Server evaluation ISOs are downloaded in English (United States).' 'WARN'
        }
        $fileName = "$($CatalogItem.Id)-Evaluation-en-us-x64.iso"
        $isoPath = Join-Path $OutDir $fileName
        Write-TaskStage 1 1 "Downloading $($CatalogItem.Name) from Microsoft" "מוריד את $($CatalogItem.Name) מהשרתים של מייקרוסופט"
        & $log "Downloading $($CatalogItem.Name) directly from Microsoft to $isoPath ..." 'INFO'
        try {
            Save-UrlToFile -Url $CatalogItem.IsoUrl -Path $isoPath -Label 'ISO' -LogCallback $LogCallback | Out-Null
            & $log "ISO downloaded successfully: $isoPath" 'OK'
            return $isoPath
        }
        catch {
            & $log "Direct download failed ($($_.Exception.Message)). Opening Microsoft Evaluation Center as a last resort..." 'ERROR'
            Start-Process $CatalogItem.EvalUrl
            return $null
        }
    }

    $archive = Find-WindowsReleaseArchive -OsId $CatalogItem.Id -Release $Release
    if ($archive) {
        & $log "Getting $($CatalogItem.Id -replace 'Win', 'Windows ') $($archive.Rel) (build $($archive.Build)) from Microsoft's official release archive..." 'INFO'
        try {
            return Invoke-WindowsEsdToIso -CatalogItem $CatalogItem -ArchiveEntry $archive -Edition $Edition -Language $Language -Architecture $Architecture -OutDir $OutDir -LogCallback $LogCallback
        }
        catch {
            & $log "Could not build $($archive.Rel): $($_.Exception.Message)" 'ERROR'
            throw
        }
    }

    $fidoPath = $null
    try { $fidoPath = Get-FidoScriptPath -WorkDir $OutDir -LogCallback $LogCallback }
    catch { & $log "Could not fetch Fido.ps1 ($($_.Exception.Message))." 'WARN' }
    Write-TaskStage 1 2 'Asking Microsoft for the download link' 'מבקש ממייקרוסופט קישור הורדה'
    & $log "Resolving official Microsoft ISO URL for $($CatalogItem.Name) [$Release | $Edition] ($Language / $Architecture)..." 'INFO'

    $fidoRel = $Release
    if ($Release -match '^([0-9]{2}H[12]|2004|1909)\b') { $fidoRel = $Matches[1] }
    $relArg = if ($fidoRel -and $fidoRel -notmatch '^Latest') { " -Rel `"$fidoRel`"" } else { '' }
    $edArg = if ($Edition -match 'Education') { ' -Ed "Edu"' } else { '' }

    $runFidoUrl = {
        param([string]$ExtraArgs)
        $psi = [System.Diagnostics.ProcessStartInfo]::new()
        $psi.FileName = 'powershell.exe'
        $psi.Arguments = "-NoProfile -ExecutionPolicy Bypass -File `"$fidoPath`" -Win $($CatalogItem.FidoWin)$ExtraArgs -GetUrl"
        $psi.RedirectStandardOutput = $true
        $psi.RedirectStandardError = $true
        $psi.UseShellExecute = $false
        $psi.CreateNoWindow = $true
        $proc = [System.Diagnostics.Process]::Start($psi)
        $stdout = $proc.StandardOutput.ReadToEnd()
        $stderr = $proc.StandardError.ReadToEnd()
        $proc.WaitForExit()
        $found = @($stdout -split "`r?`n" | ForEach-Object { $_.Trim() } | Where-Object { $_ -match '^https?://' } | Select-Object -Last 1)[0]
        $errLines = @($stdout -split "`r?`n" | Where-Object { $_ -and $_ -notmatch '^https?://' } | Select-Object -Last 3) -join ' | '
        return @{ Url = $found; Stderr = $(if ($stderr.Trim()) { $stderr.Trim() } else { $errLines }) }
    }

    $res = @{ Url = $null; Stderr = 'Fido unavailable' }
    if ($fidoPath) {
        $res = & $runFidoUrl "$relArg$edArg -Lang `"$Language`" -Arch $Architecture"
        if (-not $res.Url -and $relArg -and $res.Stderr -notmatch 'Sentinel') {
            & $log "Release '$Release' is no longer served directly by Microsoft. Falling back to Latest available release..." 'WARN'
            $res = & $runFidoUrl "$edArg -Lang `"$Language`" -Arch $Architecture"
        }
    }
    $url = $res.Url

    if (-not $url) {
        if ($script:MctCatalogUrls.ContainsKey([string]$CatalogItem.FidoWin)) {
            & $log "Microsoft's download page refused the ISO link ($($res.Stderr)). Switching to the Media Creation Tool source (official ESD -> ISO)..." 'WARN'
            if ($Release -notmatch '^Latest') {
                & $log "The Media Creation Tool source only provides the latest release, not '$Release'." 'WARN'
            }
            try {
                return Invoke-WindowsEsdToIso -CatalogItem $CatalogItem -Edition $Edition -Language $Language -Architecture $Architecture -OutDir $OutDir -LogCallback $LogCallback
            }
            catch {
                & $log "Media Creation Tool source failed: $($_.Exception.Message)" 'ERROR'
                throw
            }
        }
        & $log "Could not auto-resolve direct URL via Fido ($($res.Stderr)). Opening official Microsoft page as a last resort..." 'WARN'
        Start-Process $CatalogItem.EvalUrl
        return $null
    }

    & $log "Resolved Microsoft CDN URL: $($url.Substring(0, [math]::Min(90, $url.Length)))..." 'OK'
    $fileName = "$($CatalogItem.Id)-$Release-$Language-$Architecture.iso" -replace '[^A-Za-z0-9\.\-_]', '_'
    $isoPath = Join-Path $OutDir $fileName
    Write-TaskStage 2 2 'Downloading Windows from Microsoft' 'מוריד את Windows מהשרתים של מייקרוסופט'
    & $log "Downloading ISO to $isoPath (this may take several minutes)..." 'INFO'
    Save-UrlToFile -Url $url -Path $isoPath -Label 'ISO' -LogCallback $LogCallback | Out-Null

    & $log "ISO downloaded successfully: $isoPath" 'OK'
    return $isoPath
}

function Write-IsoToUsb {
    param(
        [Parameter(Mandatory)][string]$IsoPath,
        [Parameter(Mandatory)][int]$DiskNumber,
        [hashtable]$CustomOptions = $null,
        [string]$PartitionScheme = 'GPT',
        [string]$FileSystem = 'Auto',
        [int]$ClusterSize = 0,
        [string]$VolumeLabel = 'TECHFLEX_OS',
        [bool]$QuickFormat = $true,
        [bool]$HideUefiNtfs = $true,
        [string]$EngineMode = 'NativeRufus',
        [bool]$IncludeFixedUsb = $false,
        [string]$ToolsDir = '',
        [scriptblock]$LogCallback
    )

    $log = {
        param([string]$Msg, [string]$Lvl = 'INFO')
        if ($LogCallback) { & $LogCallback $Msg $Lvl }
    }

    if (-not (Test-Path -LiteralPath $IsoPath)) {
        throw "ISO file not found: $IsoPath"
    }

    if ($EngineMode -eq 'RufusGui') {
        Start-RufusPreconfiguredGui -IsoPath $IsoPath -FileSystem $FileSystem -IncludeFixedUsb:$IncludeFixedUsb -ToolsDir $ToolsDir -LogCallback $LogCallback | Out-Null
        return
    }

    $disk = Get-Disk -Number $DiskNumber -ErrorAction Stop
    if ($disk.IsBoot -or $disk.IsSystem -or ($disk.BusType -notin @('USB', 'UAS'))) {
        throw "Safety abort: Disk #$DiskNumber is not a USB drive (BusType=$($disk.BusType))."
    }
    $cleanLabel = if ([string]::IsNullOrWhiteSpace($VolumeLabel)) { 'TECHFLEX_OS' } else { ($VolumeLabel.Trim() -replace '[^\w\-]', '_').Substring(0, [Math]::Min(11, $VolumeLabel.Trim().Length)) }

    # Clear read-only attribute automatically if stick got write-lock attribute flagged earlier
    if ($disk.IsReadOnly) {
        & $log "Disk #$DiskNumber has Read-Only attribute set — clearing via Set-Disk..." 'WARN'
        try { Set-Disk -Number $DiskNumber -IsReadOnly $false -ErrorAction Stop } catch { }
    }

    # Resolve target filesystem via Rufus Smart logic (GPT + Auto/NTFS -> Rufus UEFI:NTFS Dual-Partition!)
    $useUefiNtfs = $false
    $uefiNtfsImg = $null
    $targetFs = $FileSystem
    if ($PartitionScheme -eq 'GPT' -and ($FileSystem -eq 'Auto' -or $FileSystem -eq 'NTFS')) {
        try {
            $uefiNtfsImg = Get-RufusUefiNtfsImage -ToolsDir $ToolsDir -LogCallback $LogCallback
            $targetFs = 'NTFS'
            $useUefiNtfs = $true
        } catch {
            if ($FileSystem -eq 'NTFS') {
                & $log "UEFI:NTFS unavailable ($($_.Exception.Message)); formatting NTFS directly." 'WARN'
                $targetFs = 'NTFS'
            } else {
                & $log "UEFI:NTFS unavailable offline; falling back cleanly to FAT32 + DISM /Split-Image." 'WARN'
                $targetFs = 'FAT32'
            }
        }
    } elseif ($FileSystem -eq 'Auto') {
        $targetFs = 'NTFS'
    }

    & $log "Rufus Engine: Formatting Disk #$DiskNumber ($($disk.FriendlyName)) | $PartitionScheme + $targetFs $(if($useUefiNtfs){'+ UEFI:NTFS'})..." 'INFO'
    Clear-Disk -Number $DiskNumber -RemoveData -RemoveOEM -Confirm:$false -ErrorAction Stop
    Initialize-Disk -Number $DiskNumber -PartitionStyle $PartitionScheme -ErrorAction Stop

    $usbLetter = $null
    $ntfsBootPart = $null
    if ($useUefiNtfs) {
        # Leave 2 MB unallocated at end of disk for Rufus UEFI:NTFS FAT12 boot partition
        $mainSize = [int64]($disk.Size - 2MB)
        $part1 = New-Partition -DiskNumber $DiskNumber -Size $mainSize -AssignDriveLetter -ErrorAction Stop
        $usbLetter = $part1.DriveLetter
        $fmtArgs = @{ DriveLetter = $usbLetter; FileSystem = 'NTFS'; NewFileSystemLabel = $cleanLabel; Full = (-not $QuickFormat); Confirm = $false; ErrorAction = 'Stop' }
        if ($ClusterSize -gt 0) { $fmtArgs['AllocationUnitSize'] = $ClusterSize }
        Format-Volume @fmtArgs | Out-Null

        # Partition 2: 1 MB Microsoft Basic Data partition carrying Rufus uefi-ntfs.img
        $ntfsBootPart = New-Partition -DiskNumber $DiskNumber -UseMaximumSize -GptType '{ebd0a0a2-b9e5-4433-87c0-68b6b72699c7}' -AssignDriveLetter -ErrorAction Stop
        try {
            Write-RufusUefiNtfsPartition -DiskNumber $DiskNumber -PartitionNumber $ntfsBootPart.PartitionNumber -ImagePath $uefiNtfsImg -HideDriveLetter:$HideUefiNtfs -LogCallback $LogCallback
        } catch {
            & $log "Raw UEFI:NTFS write fallback ($($_.Exception.Message)): formatting FAT UEFI_NTFS partition." 'WARN'
            Format-Volume -DriveLetter $ntfsBootPart.DriveLetter -FileSystem FAT -NewFileSystemLabel 'UEFI_NTFS' -Confirm:$false -ErrorAction SilentlyContinue | Out-Null
        }
    } else {
        if ($targetFs -eq 'FAT32' -and $disk.Size -gt [int64](31.9GB)) {
            & $log 'USB drive exceeds 32 GB FAT32 limit; creating 31.9 GB FAT32 UEFI boot partition...' 'INFO'
            $part = New-Partition -DiskNumber $DiskNumber -Size ([int64](31.9GB)) -AssignDriveLetter -ErrorAction Stop
        } else {
            $part = New-Partition -DiskNumber $DiskNumber -UseMaximumSize -AssignDriveLetter -ErrorAction Stop
        }
        $usbLetter = $part.DriveLetter
        if ($PartitionScheme -eq 'MBR') {
            try { Set-Partition -DiskNumber $DiskNumber -PartitionNumber $part.PartitionNumber -IsActive $true -ErrorAction SilentlyContinue } catch { }
        }
        $fmtArgs = @{ DriveLetter = $usbLetter; FileSystem = $targetFs; NewFileSystemLabel = $cleanLabel; Full = (-not $QuickFormat); Confirm = $false; ErrorAction = 'Stop' }
        if ($ClusterSize -gt 0) { $fmtArgs['AllocationUnitSize'] = $ClusterSize }
        & $log "Formatting ${usbLetter}: as $targetFs..." 'INFO'
        Format-Volume @fmtArgs | Out-Null
    }

    & $log "Mounting ISO: $IsoPath" 'INFO'
    $img = Mount-DiskImage -ImagePath $IsoPath -PassThru -ErrorAction Stop
    try {
        $isoLetter = ($img | Get-Volume).DriveLetter
        if (-not $isoLetter) { throw 'Failed to resolve mounted ISO drive letter.' }
        $srcRoot = "${isoLetter}:\"
        $dstRoot = "${usbLetter}:\"

        $wimPath = Join-Path $srcRoot 'sources\install.wim'
        $needsSplit = $false
        if ($targetFs -eq 'FAT32' -and (Test-Path -LiteralPath $wimPath)) {
            $wimSize = (Get-Item -LiteralPath $wimPath).Length
            if ($wimSize -gt 3.9GB) { $needsSplit = $true }
        }

        if ($needsSplit) {
            & $log 'install.wim exceeds 4GB FAT32 limit — copying base files and splitting WIM via DISM...' 'INFO'
            & robocopy.exe $srcRoot $dstRoot /E /XF install.wim /NFL /NDL /NJH /NJS | Out-Null
            if ($LASTEXITCODE -ge 8) { throw "robocopy failed copying ISO files to USB (ExitCode: $LASTEXITCODE)." }
            $dstSources = Join-Path $dstRoot 'sources'
            if (-not (Test-Path -LiteralPath $dstSources)) { New-Item -ItemType Directory -Path $dstSources -Force | Out-Null }
            $swmOut = Join-Path $dstSources 'install.swm'
            & $log "Running: Dism /Split-Image /ImageFile:`"$wimPath`" /SWMFile:`"$swmOut`" /FileSize:3800" 'INFO'
            & dism.exe /Split-Image /ImageFile:"$wimPath" /SWMFile:"$swmOut" /FileSize:3800 2>&1 | ForEach-Object {
                $t = "$_".Trim()
                if ($t) { & $log "  $t" 'INFO' }
            }
            if ($LASTEXITCODE -ne 0) { throw "DISM /Split-Image failed with ExitCode $LASTEXITCODE." }
        }
        else {
            & $log "Copying ISO contents from $srcRoot to $dstRoot ($targetFs)..." 'INFO'
            & robocopy.exe $srcRoot $dstRoot /E /NFL /NDL /NJH /NJS | Out-Null
            if ($LASTEXITCODE -ge 8) { throw "robocopy failed copying ISO files to USB (ExitCode: $LASTEXITCODE)." }
        }

        $bootsect = Join-Path $srcRoot 'boot\bootsect.exe'
        if (Test-Path -LiteralPath $bootsect) {
            & $log "Applying NT60 boot sector $(if($PartitionScheme -eq 'MBR'){'+ MBR '})to ${usbLetter}:..." 'INFO'
            if ($PartitionScheme -eq 'MBR') { & $bootsect /nt60 "${usbLetter}:" /force /mbr 2>&1 | Out-Null }
            else { & $bootsect /nt60 "${usbLetter}:" /force 2>&1 | Out-Null }
        }

        & $log "Bootable USB created successfully on ${usbLetter}: (Disk #$DiskNumber | $PartitionScheme | $targetFs)!" 'OK'

        if ($CustomOptions) {
            Apply-CustomUnattendedToRoot -TargetRoot $dstRoot -CustomOptions $CustomOptions -LogCallback $LogCallback
        }
    }
    finally {
        Dismount-DiskImage -ImagePath $IsoPath -ErrorAction SilentlyContinue | Out-Null
    }
}

function New-TechFlexAutounattendXml {
    param(
        [bool]$BypassWin11 = $true,
        [bool]$SkipOobe = $true,
        [bool]$DisableBitLocker = $true,
        [bool]$HasPostInstall = $false,
        [string]$LocalUsername = '',
        [string]$LocalPassword = '',
        [string]$ComputerName = '',
        [bool]$AutoLogon = $true,
        [string]$Architecture = 'amd64'
    )

    $winPeBlock = ''
    if ($BypassWin11) {
        $winPeBlock = @"
  <settings pass="windowsPE">
    <component name="Microsoft-Windows-Setup" processorArchitecture="$Architecture" publicKeyToken="31bf3856ad364e35" language="neutral" versionScope="nonSxS">
      <RunSynchronous>
        <RunSynchronousCommand wcm:action="add"><Order>1</Order><Path>reg add HKLM\SYSTEM\Setup\LabConfig /v BypassTPMCheck /t REG_DWORD /d 1 /f</Path></RunSynchronousCommand>
        <RunSynchronousCommand wcm:action="add"><Order>2</Order><Path>reg add HKLM\SYSTEM\Setup\LabConfig /v BypassSecureBootCheck /t REG_DWORD /d 1 /f</Path></RunSynchronousCommand>
        <RunSynchronousCommand wcm:action="add"><Order>3</Order><Path>reg add HKLM\SYSTEM\Setup\LabConfig /v BypassRAMCheck /t REG_DWORD /d 1 /f</Path></RunSynchronousCommand>
        <RunSynchronousCommand wcm:action="add"><Order>4</Order><Path>reg add HKLM\SYSTEM\Setup\LabConfig /v BypassCPUCheck /t REG_DWORD /d 1 /f</Path></RunSynchronousCommand>
        <RunSynchronousCommand wcm:action="add"><Order>5</Order><Path>reg add HKLM\SYSTEM\Setup\LabConfig /v BypassStorageCheck /t REG_DWORD /d 1 /f</Path></RunSynchronousCommand>
        <RunSynchronousCommand wcm:action="add"><Order>6</Order><Path>reg add HKLM\SYSTEM\Setup\LabConfig /v BypassDiskCheck /t REG_DWORD /d 1 /f</Path></RunSynchronousCommand>
        <RunSynchronousCommand wcm:action="add"><Order>7</Order><Path>reg add HKLM\SYSTEM\Setup\MoSetup /v AllowUpgradesWithUnsupportedTPMOrCPU /t REG_DWORD /d 1 /f</Path></RunSynchronousCommand>
      </RunSynchronous>
    </component>
  </settings>
"@
    }

    $compNameXml = ''
    if (-not [string]::IsNullOrWhiteSpace($ComputerName)) {
        $escPc = [System.Security.SecurityElement]::Escape($ComputerName.Trim())
        $compNameXml = "      <ComputerName>$escPc</ComputerName>`r`n"
    }

    $specBlock = ''
    if ($SkipOobe -or $DisableBitLocker -or $compNameXml) {
        $specComponents = [System.Text.StringBuilder]::new()
        if ($SkipOobe -or $DisableBitLocker) {
            [void]$specComponents.AppendLine("    <component name=`"Microsoft-Windows-Deployment`" processorArchitecture=`"$Architecture`" publicKeyToken=`"31bf3856ad364e35`" language=`"neutral`" versionScope=`"nonSxS`">")
            [void]$specComponents.AppendLine("      <RunSynchronous>")
            $ord = 1
            if ($SkipOobe) {
                [void]$specComponents.AppendLine("        <RunSynchronousCommand wcm:action=`"add`"><Order>$ord</Order><Path>reg add HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\OOBE /v BypassNRO /t REG_DWORD /d 1 /f</Path></RunSynchronousCommand>")
                $ord++
            }
            if ($DisableBitLocker) {
                [void]$specComponents.AppendLine("        <RunSynchronousCommand wcm:action=`"add`"><Order>$ord</Order><Path>reg add HKLM\SYSTEM\CurrentControlSet\Control\BitLocker /v PreventDeviceEncryption /t REG_DWORD /d 1 /f</Path></RunSynchronousCommand>")
            }
            [void]$specComponents.AppendLine("      </RunSynchronous>")
            [void]$specComponents.AppendLine("    </component>")
        }
        if ($compNameXml) {
            [void]$specComponents.AppendLine(@"
    <component name="Microsoft-Windows-Shell-Setup" processorArchitecture="$Architecture" publicKeyToken="31bf3856ad364e35" language="neutral" versionScope="nonSxS">
$compNameXml    </component>
"@)
        }
        $specBlock = "  <settings pass=`"specialize`">`r`n$($specComponents.ToString())  </settings>`r`n"
    }

    $userAccountsXml = ''
    $autoLogonXml = ''
    $reservedUsers = @('administrator', 'guest', 'defaultaccount', 'wdagutilityaccount')
    if (-not [string]::IsNullOrWhiteSpace($LocalUsername) -and ($reservedUsers -notcontains $LocalUsername.Trim().ToLowerInvariant())) {
        $escUser = [System.Security.SecurityElement]::Escape($LocalUsername.Trim())
        $escPass = [System.Security.SecurityElement]::Escape($LocalPassword)
        $userAccountsXml = @"
      <UserAccounts>
        <LocalAccounts>
          <LocalAccount wcm:action="add">
            <Name>$escUser</Name>
            <DisplayName>$escUser</DisplayName>
            <Group>Administrators</Group>
            <Password>
              <Value>$escPass</Value>
              <PlainText>true</PlainText>
            </Password>
          </LocalAccount>
        </LocalAccounts>
      </UserAccounts>
"@
        if ($AutoLogon) {
            $autoLogonXml = @"
      <AutoLogon>
        <Enabled>true</Enabled>
        <LogonCount>1</LogonCount>
        <Username>$escUser</Username>
        <Password>
          <Value>$escPass</Value>
          <PlainText>true</PlainText>
        </Password>
      </AutoLogon>
"@
        }
    }

    $oobeXml = ''
    if ($SkipOobe) {
        $oobeXml = @"
      <OOBE>
        <HideEULAPage>true</HideEULAPage>
        <HideOEMRegistrationScreen>true</HideOEMRegistrationScreen>
        <HideOnlineAccountScreens>true</HideOnlineAccountScreens>
        <HideWirelessSetupInOOBE>true</HideWirelessSetupInOOBE>
        <ProtectYourPC>3</ProtectYourPC>
      </OOBE>
"@
    }

    $firstLogonXml = ''
    if ($HasPostInstall) {
        $firstLogonXml = @"
      <FirstLogonCommands>
        <SynchronousCommand wcm:action="add">
          <Order>1</Order>
          <Description>TechFlex Post-Install Automation</Description>
          <CommandLine>powershell.exe -NoProfile -ExecutionPolicy Bypass -File C:\TechFlexPostInstall\postinstall.ps1</CommandLine>
        </SynchronousCommand>
      </FirstLogonCommands>
"@
    }

    return @"
<?xml version="1.0" encoding="utf-8"?>
<unattend xmlns="urn:schemas-microsoft-com:unattend" xmlns:wcm="http://schemas.microsoft.com/WMIConfig/2002/State">
$winPeBlock$specBlock  <settings pass="oobeSystem">
    <component name="Microsoft-Windows-Shell-Setup" processorArchitecture="$Architecture" publicKeyToken="31bf3856ad364e35" language="neutral" versionScope="nonSxS">
$oobeXml$userAccountsXml$autoLogonXml$firstLogonXml    </component>
  </settings>
</unattend>
"@
}

function Apply-CustomUnattendedToRoot {
    param(
        [Parameter(Mandatory)][string]$TargetRoot,
        [Parameter(Mandatory)][hashtable]$CustomOptions,
        [scriptblock]$LogCallback
    )

    $log = {
        param([string]$Msg, [string]$Lvl = 'INFO')
        if ($LogCallback) { & $LogCallback $Msg $Lvl }
    }

    $hasApps = ($CustomOptions.WingetIds -and $CustomOptions.WingetIds.Count -gt 0)
    $hasDebloat = [bool]$CustomOptions.AutoDebloat
    $hasPost = ($hasApps -or $hasDebloat)

    $hasBitLocker = if ($CustomOptions.ContainsKey('DisableBitLocker')) { [bool]$CustomOptions.DisableBitLocker } else { $true }
    $archVal = if ([string]$CustomOptions.Architecture -eq 'x86') { 'x86' } elseif ([string]$CustomOptions.Architecture -eq 'arm64') { 'arm64' } else { 'amd64' }
    $xml = New-TechFlexAutounattendXml `
        -BypassWin11 ([bool]$CustomOptions.BypassWin11) `
        -SkipOobe ([bool]$CustomOptions.SkipOobe) `
        -DisableBitLocker $hasBitLocker `
        -HasPostInstall $hasPost `
        -LocalUsername ([string]$CustomOptions.LocalUsername) `
        -LocalPassword ([string]$CustomOptions.LocalPassword) `
        -ComputerName ([string]$CustomOptions.ComputerName) `
        -AutoLogon ([bool]$CustomOptions.AutoLogon) `
        -Architecture $archVal
    $unattendPath = Join-Path $TargetRoot 'autounattend.xml'
    [System.IO.File]::WriteAllText($unattendPath, $xml, [System.Text.UTF8Encoding]::new($false))
    & $log "Injected autounattend.xml (BypassWin11=$($CustomOptions.BypassWin11), SkipOobe=$($CustomOptions.SkipOobe), PostInstall=$hasPost)." 'OK'

    if ($hasPost) {
        $postDir = Join-Path $TargetRoot 'sources\$OEM$\$1\TechFlexPostInstall'
        if (-not (Test-Path -LiteralPath $postDir)) {
            New-Item -ItemType Directory -Path $postDir -Force | Out-Null
        }

        $sb = [System.Text.StringBuilder]::new()
        [void]$sb.AppendLine('# TechFlex Toolkit Automated Post-Install Script')
        [void]$sb.AppendLine('$ErrorActionPreference = "SilentlyContinue"')
        [void]$sb.AppendLine('Start-Transcript -Path "C:\TechFlexPostInstall\postinstall.log" -Append')

        if ($hasDebloat) {
            [void]$sb.AppendLine('# === Auto-Debloat & Privacy Hardening ===')
            [void]$sb.AppendLine('foreach ($pat in @("Clipchamp.Clipchamp","Microsoft.BingNews","Microsoft.BingWeather","Microsoft.GetHelp","Microsoft.Getstarted","Microsoft.MicrosoftOfficeHub","Microsoft.MicrosoftSolitaireCollection","Microsoft.People","Microsoft.WindowsFeedbackHub","Microsoft.XboxGamingOverlay","Microsoft.YourPhone","Microsoft.549981C3F5F10","MicrosoftTeams")) {')
            [void]$sb.AppendLine('  Get-AppxPackage -Name "*$pat*" -AllUsers | Remove-AppxPackage -AllUsers')
            [void]$sb.AppendLine('  Get-AppxProvisionedPackage -Online | Where-Object { $_.DisplayName -like "*$pat*" } | Remove-AppxProvisionedPackage -Online | Out-Null')
            [void]$sb.AppendLine('}')
            [void]$sb.AppendLine('reg add "HKLM\SOFTWARE\Policies\Microsoft\Windows\DataCollection" /v AllowTelemetry /t REG_DWORD /d 0 /f | Out-Null')
            [void]$sb.AppendLine('reg add "HKCU\Software\Policies\Microsoft\Windows\Explorer" /v DisableSearchBoxSuggestions /t REG_DWORD /d 1 /f | Out-Null')
            [void]$sb.AppendLine('reg add "HKCU\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced" /v HideFileExt /t REG_DWORD /d 0 /f | Out-Null')
            [void]$sb.AppendLine('reg add "HKCU\Software\Classes\CLSID\{86ca1aa0-34aa-4e8b-a509-50c905bae2a2}\InprocServer32" /ve /t REG_SZ /d "" /f | Out-Null')
        }

        if ($hasApps) {
            [void]$sb.AppendLine('# === Post-Install Software (OfflineApps first, then winget) ===')
            [void]$sb.AppendLine('if (Get-Command winget.exe -ErrorAction SilentlyContinue) { winget source update --disable-interactivity | Out-Null }')
            $catalog = if (Get-Command Get-TechFlexAppCatalog -ErrorAction SilentlyContinue) { @(Get-TechFlexAppCatalog) } else { @() }
            $offlineSrc = [string]$CustomOptions.OfflineAppsDir
            $offlineDst = Join-Path $postDir 'OfflineApps'
            foreach ($wid in $CustomOptions.WingetIds) {
                $copiedLocal = $false
                if ($offlineSrc -and (Test-Path -LiteralPath $offlineSrc)) {
                    $sub = Join-Path $offlineSrc $wid
                    if (Test-Path -LiteralPath $sub) {
                        $dstSub = Join-Path $offlineDst $wid
                        New-Item -ItemType Directory -Path $dstSub -Force | Out-Null
                        Copy-Item -Path (Join-Path $sub '*') -Destination $dstSub -Recurse -Force -ErrorAction SilentlyContinue
                        $copiedLocal = $true
                    }
                }
                if ($copiedLocal) {
                    $catMatch = $catalog | Where-Object { $_.WingetId -eq $wid } | Select-Object -First 1
                    $silentFlags = if ($catMatch -and $catMatch.SilentArgs) { $catMatch.SilentArgs } else { '/S' }
                    $escapedFlags = $silentFlags -replace "'", "''"
                    [void]$sb.AppendLine("Get-ChildItem -Path `"C:\TechFlexPostInstall\OfflineApps\$wid`" -File | Select-Object -First 1 | ForEach-Object { if (`$_.Extension -eq '.msi') { Start-Process msiexec.exe -ArgumentList `"/i `"`"`$(`$_.FullName)`"`" /qn /norestart`" -Wait } elseif (`$_.Extension -in @('.msix','.appx','.msixbundle','.appxbundle')) { Add-AppxPackage -Path `$_.FullName } else { Start-Process `$_.FullName -ArgumentList '$escapedFlags' -Wait } }")
                }
                else {
                    [void]$sb.AppendLine("winget install --id $wid --exact --silent --accept-package-agreements --accept-source-agreements")
                }
            }
        }

        [void]$sb.AppendLine('Stop-Transcript')
        $postScriptPath = Join-Path $postDir 'postinstall.ps1'
        [System.IO.File]::WriteAllText($postScriptPath, $sb.ToString(), [System.Text.UTF8Encoding]::new($false))
        & $log "Staged FirstLogon postinstall.ps1 ($($CustomOptions.WingetIds.Count) app(s), Debloat=$hasDebloat)." 'OK'
    }
}

function New-CustomWindowsIso {
    param(
        [Parameter(Mandatory)][string]$SourceIsoPath,
        [Parameter(Mandatory)][string]$OutputIsoPath,
        [Parameter(Mandatory)][hashtable]$CustomOptions,
        [scriptblock]$LogCallback
    )

    $log = {
        param([string]$Msg, [string]$Lvl = 'INFO')
        if ($LogCallback) { & $LogCallback $Msg $Lvl }
    }

    $stageDir = Join-Path $env:TEMP ("TechFlexIsoStage_" + (Get-Date -Format 'yyyyMMddHHmmss'))
    New-Item -ItemType Directory -Path $stageDir -Force | Out-Null

    & $log "Mounting source ISO: $SourceIsoPath" 'INFO'
    $img = Mount-DiskImage -ImagePath $SourceIsoPath -PassThru -ErrorAction Stop
    try {
        $isoLetter = ($img | Get-Volume).DriveLetter
        if (-not $isoLetter) { throw 'Failed to resolve mounted ISO drive letter.' }
        $srcRoot = "${isoLetter}:\"
        & $log "Extracting ISO contents to staging folder..." 'INFO'
        & robocopy.exe $srcRoot $stageDir /E /NFL /NDL /NJH /NJS | Out-Null
        if ($LASTEXITCODE -ge 8) { throw "robocopy failed extracting source ISO (ExitCode: $LASTEXITCODE)." }

        # Clear read-only attributes from extracted ISO files
        Get-ChildItem -Path $stageDir -Recurse -Force -ErrorAction SilentlyContinue | ForEach-Object {
            if ($_.Attributes -band [IO.FileAttributes]::ReadOnly) {
                $_.Attributes = $_.Attributes -bxor [IO.FileAttributes]::ReadOnly
            }
        }

        Apply-CustomUnattendedToRoot -TargetRoot $stageDir -CustomOptions $CustomOptions -LogCallback $LogCallback

        New-IsoFromFolder -SourceDir $stageDir -OutputIsoPath $OutputIsoPath -VolumeName 'TECHFLEX_CUSTOM' -LogCallback $LogCallback | Out-Null

        & $log "Custom ISO created successfully: $OutputIsoPath" 'OK'
    }
    finally {
        Dismount-DiskImage -ImagePath $SourceIsoPath -ErrorAction SilentlyContinue | Out-Null
        if (Test-Path -LiteralPath $stageDir) { Remove-Item -LiteralPath $stageDir -Recurse -Force -ErrorAction SilentlyContinue }
    }
}
