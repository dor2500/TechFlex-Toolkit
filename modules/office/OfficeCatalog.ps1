# OfficeCatalog.ps1
# Data catalog for Office versions (2007-2024 & Microsoft 365), editions, apps, add-ons, and languages.

function Get-OfficeVersionsCatalog {
    [CmdletBinding()]
    param()

    return @(
        [PSCustomObject]@{
            Id             = 'M365'
            ShortName      = '365'
            ProductName    = 'Microsoft 365'
            SupportEnds    = ''
            DisplayName    = 'Microsoft 365 (Office 365)'
            Year           = 365
            Engine         = 'ODT'
            DefaultChannel = 'Current'
            Editions       = @(
                [PSCustomObject]@{ Name = 'Microsoft 365 Apps for Enterprise'; ProductId = 'O365ProPlusRetail'; Channel = 'Current' },
                [PSCustomObject]@{ Name = 'Microsoft 365 Apps for Business';   ProductId = 'O365BusinessRetail'; Channel = 'Current' },
                [PSCustomObject]@{ Name = 'Microsoft 365 Family / Personal';     ProductId = 'O365HomePremRetail'; Channel = 'Current' }
            )
            VisioOptions   = @(
                [PSCustomObject]@{ Name = 'None'; ProductId = '' },
                [PSCustomObject]@{ Name = 'Visio Plan 2 (M365)'; ProductId = 'VisioProRetail' },
                [PSCustomObject]@{ Name = 'Visio Standard (M365)'; ProductId = 'VisioStdRetail' }
            )
            ProjectOptions = @(
                [PSCustomObject]@{ Name = 'None'; ProductId = '' },
                [PSCustomObject]@{ Name = 'Project Plan 3/5 (M365)'; ProductId = 'ProjectProRetail' },
                [PSCustomObject]@{ Name = 'Project Standard (M365)'; ProductId = 'ProjectStdRetail' }
            )
        },
        [PSCustomObject]@{
            Id             = '2024'
            ShortName      = '2024'
            ProductName    = 'Office 2024'
            SupportEnds    = '2029-10-09'
            DisplayName    = 'Office 2024'
            Year           = 2024
            Engine         = 'ODT'
            DefaultChannel = 'PerpetualVL2024'
            Editions       = @(
                [PSCustomObject]@{ Name = 'Office LTSC Professional Plus 2024 (Volume)'; ProductId = 'ProPlus2024Volume'; Channel = 'PerpetualVL2024' },
                [PSCustomObject]@{ Name = 'Office Professional Plus 2024 (Retail)';      ProductId = 'ProPlus2024Retail'; Channel = 'Current' },
                [PSCustomObject]@{ Name = 'Office LTSC Standard 2024 (Volume)';          ProductId = 'Standard2024Volume'; Channel = 'PerpetualVL2024' },
                [PSCustomObject]@{ Name = 'Office Home & Business 2024 (Retail)';        ProductId = 'HomeBusiness2024Retail'; Channel = 'Current' },
                [PSCustomObject]@{ Name = 'Office Home 2024 (Retail)';                   ProductId = 'Home2024Retail'; Channel = 'Current' }
            )
            VisioOptions   = @(
                [PSCustomObject]@{ Name = 'None'; ProductId = '' },
                [PSCustomObject]@{ Name = 'Visio LTSC Professional 2024 (Volume)'; ProductId = 'VisioPro2024Volume' },
                [PSCustomObject]@{ Name = 'Visio LTSC Standard 2024 (Volume)';     ProductId = 'VisioStd2024Volume' },
                [PSCustomObject]@{ Name = 'Visio Professional 2024 (Retail)';      ProductId = 'VisioPro2024Retail' }
            )
            ProjectOptions = @(
                [PSCustomObject]@{ Name = 'None'; ProductId = '' },
                [PSCustomObject]@{ Name = 'Project Professional 2024 (Volume)'; ProductId = 'ProjectPro2024Volume' },
                [PSCustomObject]@{ Name = 'Project Standard 2024 (Volume)';     ProductId = 'ProjectStd2024Volume' },
                [PSCustomObject]@{ Name = 'Project Professional 2024 (Retail)'; ProductId = 'ProjectPro2024Retail' }
            )
        },
        [PSCustomObject]@{
            Id             = '2021'
            ShortName      = '2021'
            ProductName    = 'Office 2021'
            SupportEnds    = '2026-10-13'
            DisplayName    = 'Office 2021'
            Year           = 2021
            Engine         = 'ODT'
            DefaultChannel = 'PerpetualVL2021'
            Editions       = @(
                [PSCustomObject]@{ Name = 'Office LTSC Professional Plus 2021 (Volume)'; ProductId = 'ProPlus2021Volume'; Channel = 'PerpetualVL2021' },
                [PSCustomObject]@{ Name = 'Office Professional Plus 2021 (Retail)';      ProductId = 'ProPlus2021Retail'; Channel = 'Current' },
                [PSCustomObject]@{ Name = 'Office LTSC Standard 2021 (Volume)';          ProductId = 'Standard2021Volume'; Channel = 'PerpetualVL2021' },
                [PSCustomObject]@{ Name = 'Office Home & Business 2021 (Retail)';        ProductId = 'HomeBusiness2021Retail'; Channel = 'Current' },
                [PSCustomObject]@{ Name = 'Office Home & Student 2021 (Retail)';         ProductId = 'HomeStudent2021Retail'; Channel = 'Current' }
            )
            VisioOptions   = @(
                [PSCustomObject]@{ Name = 'None'; ProductId = '' },
                [PSCustomObject]@{ Name = 'Visio LTSC Professional 2021 (Volume)'; ProductId = 'VisioPro2021Volume' },
                [PSCustomObject]@{ Name = 'Visio LTSC Standard 2021 (Volume)';     ProductId = 'VisioStd2021Volume' },
                [PSCustomObject]@{ Name = 'Visio Professional 2021 (Retail)';      ProductId = 'VisioPro2021Retail' }
            )
            ProjectOptions = @(
                [PSCustomObject]@{ Name = 'None'; ProductId = '' },
                [PSCustomObject]@{ Name = 'Project Professional 2021 (Volume)'; ProductId = 'ProjectPro2021Volume' },
                [PSCustomObject]@{ Name = 'Project Standard 2021 (Volume)';     ProductId = 'ProjectStd2021Volume' },
                [PSCustomObject]@{ Name = 'Project Professional 2021 (Retail)'; ProductId = 'ProjectPro2021Retail' }
            )
        },
        [PSCustomObject]@{
            Id             = '2019'
            ShortName      = '2019'
            ProductName    = 'Office 2019'
            SupportEnds    = '2025-10-14'
            DisplayName    = 'Office 2019'
            Year           = 2019
            Engine         = 'ODT'
            DefaultChannel = 'PerpetualVL2019'
            Editions       = @(
                [PSCustomObject]@{ Name = 'Office Professional Plus 2019 (Volume)'; ProductId = 'ProPlus2019Volume'; Channel = 'PerpetualVL2019' },
                [PSCustomObject]@{ Name = 'Office Professional Plus 2019 (Retail)'; ProductId = 'ProPlus2019Retail'; Channel = 'Current' },
                [PSCustomObject]@{ Name = 'Office Standard 2019 (Volume)';          ProductId = 'Standard2019Volume'; Channel = 'PerpetualVL2019' },
                [PSCustomObject]@{ Name = 'Office Home & Business 2019 (Retail)';   ProductId = 'HomeBusiness2019Retail'; Channel = 'Current' },
                [PSCustomObject]@{ Name = 'Office Home & Student 2019 (Retail)';    ProductId = 'HomeStudent2019Retail'; Channel = 'Current' }
            )
            VisioOptions   = @(
                [PSCustomObject]@{ Name = 'None'; ProductId = '' },
                [PSCustomObject]@{ Name = 'Visio Professional 2019 (Volume)'; ProductId = 'VisioPro2019Volume' },
                [PSCustomObject]@{ Name = 'Visio Standard 2019 (Volume)';     ProductId = 'VisioStd2019Volume' },
                [PSCustomObject]@{ Name = 'Visio Professional 2019 (Retail)'; ProductId = 'VisioPro2019Retail' }
            )
            ProjectOptions = @(
                [PSCustomObject]@{ Name = 'None'; ProductId = '' },
                [PSCustomObject]@{ Name = 'Project Professional 2019 (Volume)'; ProductId = 'ProjectPro2019Volume' },
                [PSCustomObject]@{ Name = 'Project Standard 2019 (Volume)';     ProductId = 'ProjectStd2019Volume' },
                [PSCustomObject]@{ Name = 'Project Professional 2019 (Retail)'; ProductId = 'ProjectPro2019Retail' }
            )
        },
        [PSCustomObject]@{
            Id             = '2016'
            ShortName      = '2016'
            ProductName    = 'Office 2016'
            SupportEnds    = '2025-10-14'
            DisplayName    = 'Office 2016'
            Year           = 2016
            Engine         = 'ODT'
            DefaultChannel = 'Broad'
            Editions       = @(
                [PSCustomObject]@{ Name = 'Office Professional Plus 2016 (Retail / C2R)'; ProductId = 'ProPlusRetail'; Channel = 'Broad' },
                [PSCustomObject]@{ Name = 'Office Standard 2016 (Retail / C2R)';          ProductId = 'StandardRetail'; Channel = 'Broad' },
                [PSCustomObject]@{ Name = 'Office Home & Business 2016 (Retail)';         ProductId = 'HomeBusinessRetail'; Channel = 'Broad' },
                [PSCustomObject]@{ Name = 'Office Home & Student 2016 (Retail)';          ProductId = 'HomeStudentRetail'; Channel = 'Broad' }
            )
            VisioOptions   = @(
                [PSCustomObject]@{ Name = 'None'; ProductId = '' },
                [PSCustomObject]@{ Name = 'Visio Professional 2016 (Retail)'; ProductId = 'VisioProRetail' },
                [PSCustomObject]@{ Name = 'Visio Standard 2016 (Retail)';     ProductId = 'VisioStdRetail' }
            )
            ProjectOptions = @(
                [PSCustomObject]@{ Name = 'None'; ProductId = '' },
                [PSCustomObject]@{ Name = 'Project Professional 2016 (Retail)'; ProductId = 'ProjectProRetail' },
                [PSCustomObject]@{ Name = 'Project Standard 2016 (Retail)';     ProductId = 'ProjectStdRetail' }
            )
        },
        [PSCustomObject]@{
            Id             = '2013'
            ShortName      = '2013'
            ProductName    = 'Office 2013'
            SupportEnds    = '2023-04-11'
            DisplayName    = 'Office 2013'
            Year           = 2013
            Engine         = 'ODT2013'
            DefaultChannel = 'Current'
            Editions       = @(
                [PSCustomObject]@{ Name = 'Office Professional Plus 2013 (C2R / MSI)'; ProductId = 'ProPlusRetail'; Channel = 'Current' },
                [PSCustomObject]@{ Name = 'Office Home & Business 2013 (C2R / MSI)';   ProductId = 'HomeBusinessRetail'; Channel = 'Current' },
                [PSCustomObject]@{ Name = 'Office Home & Student 2013 (C2R / MSI)';    ProductId = 'HomeStudentRetail'; Channel = 'Current' }
            )
            VisioOptions   = @(
                [PSCustomObject]@{ Name = 'None'; ProductId = '' },
                [PSCustomObject]@{ Name = 'Visio Professional 2013'; ProductId = 'VisioProRetail' },
                [PSCustomObject]@{ Name = 'Visio Standard 2013';     ProductId = 'VisioStdRetail' }
            )
            ProjectOptions = @(
                [PSCustomObject]@{ Name = 'None'; ProductId = '' },
                [PSCustomObject]@{ Name = 'Project Professional 2013'; ProductId = 'ProjectProRetail' },
                [PSCustomObject]@{ Name = 'Project Standard 2013';     ProductId = 'ProjectStdRetail' }
            )
        },
        [PSCustomObject]@{
            Id             = '2010'
            ShortName      = '2010'
            ProductName    = 'Office 2010'
            SupportEnds    = '2020-10-13'
            DisplayName    = 'Office 2010 (Legacy MSI)'
            Year           = 2010
            Engine         = 'MSI'
            DefaultChannel = 'MSI'
            Editions       = @(
                [PSCustomObject]@{ Name = 'Office Professional Plus 2010 (MSI)'; ProductId = 'ProPlus'; Channel = 'MSI' },
                [PSCustomObject]@{ Name = 'Office Standard 2010 (MSI)';          ProductId = 'Standard'; Channel = 'MSI' },
                [PSCustomObject]@{ Name = 'Office Home & Business 2010 (MSI)';   ProductId = 'HomeBusiness'; Channel = 'MSI' }
            )
            VisioOptions   = @(
                [PSCustomObject]@{ Name = 'None'; ProductId = '' },
                [PSCustomObject]@{ Name = 'Visio 2010 (Separate MSI Setup)'; ProductId = 'Visio2010' }
            )
            ProjectOptions = @(
                [PSCustomObject]@{ Name = 'None'; ProductId = '' },
                [PSCustomObject]@{ Name = 'Project 2010 (Separate MSI Setup)'; ProductId = 'Project2010' }
            )
        },
        [PSCustomObject]@{
            Id             = '2007'
            ShortName      = '2007'
            ProductName    = 'Office 2007'
            SupportEnds    = '2017-10-10'
            DisplayName    = 'Office 2007 (Legacy MSI)'
            Year           = 2007
            Engine         = 'MSI'
            DefaultChannel = 'MSI'
            Editions       = @(
                [PSCustomObject]@{ Name = 'Office Enterprise 2007 (MSI)';        ProductId = 'Enterprise'; Channel = 'MSI' },
                [PSCustomObject]@{ Name = 'Office Professional Plus 2007 (MSI)'; ProductId = 'ProPlus'; Channel = 'MSI' },
                [PSCustomObject]@{ Name = 'Office Standard 2007 (MSI)';          ProductId = 'Standard'; Channel = 'MSI' }
            )
            VisioOptions   = @(
                [PSCustomObject]@{ Name = 'None'; ProductId = '' },
                [PSCustomObject]@{ Name = 'Visio 2007 (Separate MSI Setup)'; ProductId = 'Visio2007' }
            )
            ProjectOptions = @(
                [PSCustomObject]@{ Name = 'None'; ProductId = '' },
                [PSCustomObject]@{ Name = 'Project 2007 (Separate MSI Setup)'; ProductId = 'Project2007' }
            )
        }
    )
}

function Get-OfficeAppsCatalog {
    [CmdletBinding()]
    param()

    return @(
        [PSCustomObject]@{ Id = 'Word'; Name = 'Microsoft Word'; Short = 'Word'; Letter = 'W'; Color = '#185ABD'; OdtExcludeId = 'Word'; MsiOptionId = 'WORDFiles'; DefaultSelected = $true; Category = 'Core' },
        [PSCustomObject]@{ Id = 'Excel'; Name = 'Microsoft Excel'; Short = 'Excel'; Letter = 'X'; Color = '#107C41'; OdtExcludeId = 'Excel'; MsiOptionId = 'EXCELFiles'; DefaultSelected = $true; Category = 'Core' },
        [PSCustomObject]@{ Id = 'PowerPoint'; Name = 'Microsoft PowerPoint'; Short = 'PowerPoint'; Letter = 'P'; Color = '#C43E1C'; OdtExcludeId = 'PowerPoint'; MsiOptionId = 'PPTFiles'; DefaultSelected = $true; Category = 'Core' },
        [PSCustomObject]@{ Id = 'Outlook'; Name = 'Microsoft Outlook'; Short = 'Outlook'; Letter = 'O'; Color = '#0F6CBD'; OdtExcludeId = 'Outlook'; MsiOptionId = 'OUTLOOKFiles'; DefaultSelected = $true; Category = 'Core' },
        [PSCustomObject]@{ Id = 'OneNote'; Name = 'Microsoft OneNote'; Short = 'OneNote'; Letter = 'N'; Color = '#7719AA'; OdtExcludeId = 'OneNote'; MsiOptionId = 'OneNoteFiles'; DefaultSelected = $true; Category = 'Core' },
        [PSCustomObject]@{ Id = 'Access'; Name = 'Microsoft Access'; Short = 'Access'; Letter = 'A'; Color = '#A4262C'; OdtExcludeId = 'Access'; MsiOptionId = 'ACCESSFiles'; DefaultSelected = $false; Category = 'Extra' },
        [PSCustomObject]@{ Id = 'Publisher'; Name = 'Microsoft Publisher'; Short = 'Publisher'; Letter = 'P'; Color = '#077568'; OdtExcludeId = 'Publisher'; MsiOptionId = 'PUBPrimary'; DefaultSelected = $false; Category = 'Extra' },
        [PSCustomObject]@{ Id = 'Teams'; Name = 'Microsoft Teams'; Short = 'Teams'; Letter = 'T'; Color = '#5059C9'; OdtExcludeId = 'Teams'; MsiOptionId = ''; DefaultSelected = $false; Category = 'Extra' },
        [PSCustomObject]@{ Id = 'OneDrive'; Name = 'OneDrive Desktop'; Short = 'OneDrive'; Letter = 'D'; Color = '#0364B8'; OdtExcludeId = 'OneDrive'; MsiOptionId = ''; DefaultSelected = $false; Category = 'Extra' },
        [PSCustomObject]@{ Id = 'Lync'; Name = 'Skype for Business / Lync'; Short = 'Skype for Business'; Letter = 'S'; Color = '#00708F'; OdtExcludeId = 'Lync'; MsiOptionId = ''; DefaultSelected = $false; Category = 'Extra' },
        [PSCustomObject]@{ Id = 'Groove'; Name = 'OneDrive for Business (Groove)'; Short = 'Groove'; Letter = 'G'; Color = '#3B5998'; OdtExcludeId = 'Groove'; MsiOptionId = 'GrooveFiles'; DefaultSelected = $false; Category = 'Extra' },
        [PSCustomObject]@{ Id = 'InfoPath'; Name = 'Microsoft InfoPath (Legacy)'; Short = 'InfoPath'; Letter = 'I'; Color = '#742774'; OdtExcludeId = 'InfoPath'; MsiOptionId = 'XDOCSFiles'; DefaultSelected = $false; Category = 'Legacy' },
        [PSCustomObject]@{ Id = 'Bing'; Name = 'Bing Search Extension'; Short = 'Bing search'; Letter = 'B'; Color = '#00695C'; OdtExcludeId = 'Bing'; MsiOptionId = ''; DefaultSelected = $false; Category = 'Extra' }
    )
}

function Get-OfficeAvailableAppIds {
    # Apps that ship with an edition, so the GUI never offers one that cannot be installed.
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)][string]$VersionId,
        [Parameter(Mandatory)][string]$ProductId
    )

    $base = @('Word', 'Excel', 'PowerPoint', 'OneNote')
    if ($ProductId -match '^Home(Student)?(20\d\d)?Retail$') { $ids = $base }
    elseif ($ProductId -match '^HomeBusiness') { $ids = $base + 'Outlook' }
    elseif ($ProductId -match '^Standard') { $ids = $base + @('Outlook', 'Publisher') }
    elseif ($ProductId -eq 'O365HomePremRetail') { $ids = $base + @('Outlook', 'Access') }
    else { $ids = $base + @('Outlook', 'Access', 'Publisher', 'Lync', 'Groove') }

    switch ($VersionId) {
        # Publisher was retired in October 2026 and never shipped with Office 2024
        'M365'  { $ids = @($ids -ne 'Publisher') + @('Teams', 'OneDrive', 'Bing') }
        '2024'  { $ids = @($ids -ne 'Publisher') + 'OneDrive' }
        '2021'  { $ids = $ids + @('Teams', 'OneDrive') }
        '2019'  { $ids = $ids + @('Teams', 'OneDrive') }
        '2016'  { $ids = $ids + 'OneDrive' }
        default {
            # InfoPath came with the Professional Plus and Enterprise suites up to 2013
            if ($ProductId -match '^(ProPlus|Enterprise)') { $ids = $ids + 'InfoPath' }
            if ($VersionId -ne '2013') { $ids = @($ids -ne 'Lync') }
        }
    }
    return $ids
}

function Get-OfficeEditionAddOns {
    # Volume and retail add-ons cannot be mixed with the other licence type in one installation.
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)][object[]]$Options,
        [Parameter(Mandatory)][string]$ProductId
    )

    if ($ProductId -notmatch '20\d\d(Volume|Retail)$') { return $Options }
    $licence = $Matches[1]
    return @($Options | Where-Object { $_.ProductId -eq '' -or $_.ProductId.EndsWith($licence) })
}

function Get-OfficeEditionChannels {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)][string]$Engine,
        [Parameter(Mandatory)][object]$Edition
    )

    if ($Engine -ne 'ODT') { return @() }
    $all = Get-OfficeUpdateChannels
    if ($Edition.Channel -like 'PerpetualVL*') { return @($all | Where-Object { $_.Id -eq $Edition.Channel }) }
    $ids = if ($Edition.Channel -eq 'Broad') { @('Broad', 'Current', 'MonthlyEnterprise') } else { @('Current', 'MonthlyEnterprise', 'SemiAnnual') }
    return @($all | Where-Object { $ids -contains $_.Id })
}

function Get-OfficeLanguagesCatalog {
    [CmdletBinding()]
    param()

    return @(
        [PSCustomObject]@{ Code = 'MatchOS'; Name = 'Match Windows OS Language';          NativeName = 'Auto (MatchOS)';   DefaultSelected = $false },
        [PSCustomObject]@{ Code = 'he-il';   Name = 'Hebrew (Israel)';                    NativeName = 'עברית';            DefaultSelected = $true  },
        [PSCustomObject]@{ Code = 'en-us';   Name = 'English (United States)';            NativeName = 'English (US)';     DefaultSelected = $true  },
        [PSCustomObject]@{ Code = 'en-gb';   Name = 'English (United Kingdom)';           NativeName = 'English (UK)';     DefaultSelected = $false },
        [PSCustomObject]@{ Code = 'ar-sa';   Name = 'Arabic (Saudi Arabia)';              NativeName = 'العربية';          DefaultSelected = $false },
        [PSCustomObject]@{ Code = 'ru-ru';   Name = 'Russian';                            NativeName = 'Русский';          DefaultSelected = $false },
        [PSCustomObject]@{ Code = 'fr-fr';   Name = 'French';                             NativeName = 'Français';         DefaultSelected = $false },
        [PSCustomObject]@{ Code = 'de-de';   Name = 'German';                             NativeName = 'Deutsch';          DefaultSelected = $false },
        [PSCustomObject]@{ Code = 'es-es';   Name = 'Spanish';                            NativeName = 'Español';          DefaultSelected = $false },
        [PSCustomObject]@{ Code = 'it-it';   Name = 'Italian';                            NativeName = 'Italiano';         DefaultSelected = $false },
        [PSCustomObject]@{ Code = 'pt-br';   Name = 'Portuguese (Brazil)';                NativeName = 'Português (BR)';   DefaultSelected = $false },
        [PSCustomObject]@{ Code = 'pt-pt';   Name = 'Portuguese (Portugal)';              NativeName = 'Português (PT)';   DefaultSelected = $false },
        [PSCustomObject]@{ Code = 'nl-nl';   Name = 'Dutch';                              NativeName = 'Nederlands';       DefaultSelected = $false },
        [PSCustomObject]@{ Code = 'pl-pl';   Name = 'Polish';                             NativeName = 'Polski';           DefaultSelected = $false },
        [PSCustomObject]@{ Code = 'tr-tr';   Name = 'Turkish';                            NativeName = 'Türkçe';           DefaultSelected = $false },
        [PSCustomObject]@{ Code = 'uk-ua';   Name = 'Ukrainian';                          NativeName = 'Українська';       DefaultSelected = $false },
        [PSCustomObject]@{ Code = 'ja-jp';   Name = 'Japanese';                           NativeName = '日本語';           DefaultSelected = $false },
        [PSCustomObject]@{ Code = 'zh-cn';   Name = 'Chinese (Simplified)';               NativeName = '简体中文';         DefaultSelected = $false },
        [PSCustomObject]@{ Code = 'zh-tw';   Name = 'Chinese (Traditional)';              NativeName = '繁體中文';         DefaultSelected = $false },
        [PSCustomObject]@{ Code = 'ko-kr';   Name = 'Korean';                             NativeName = '한국어';           DefaultSelected = $false },
        [PSCustomObject]@{ Code = 'hi-in';   Name = 'Hindi';                              NativeName = 'हिन्दी';            DefaultSelected = $false },
        [PSCustomObject]@{ Code = 'sv-se';   Name = 'Swedish';                            NativeName = 'Svenska';          DefaultSelected = $false },
        [PSCustomObject]@{ Code = 'da-dk';   Name = 'Danish';                             NativeName = 'Dansk';            DefaultSelected = $false },
        [PSCustomObject]@{ Code = 'nb-no';   Name = 'Norwegian (Bokmål)';                 NativeName = 'Norsk';            DefaultSelected = $false },
        [PSCustomObject]@{ Code = 'fi-fi';   Name = 'Finnish';                            NativeName = 'Suomi';            DefaultSelected = $false },
        [PSCustomObject]@{ Code = 'el-gr';   Name = 'Greek';                              NativeName = 'Ελληνικά';         DefaultSelected = $false },
        [PSCustomObject]@{ Code = 'cs-cz';   Name = 'Czech';                              NativeName = 'Čeština';          DefaultSelected = $false },
        [PSCustomObject]@{ Code = 'ro-ro';   Name = 'Romanian';                           NativeName = 'Română';           DefaultSelected = $false },
        [PSCustomObject]@{ Code = 'hu-hu';   Name = 'Hungarian';                          NativeName = 'Magyar';           DefaultSelected = $false },
        [PSCustomObject]@{ Code = 'th-th';   Name = 'Thai';                               NativeName = 'ไทย';              DefaultSelected = $false },
        [PSCustomObject]@{ Code = 'vi-vn';   Name = 'Vietnamese';                         NativeName = 'Tiếng Việt';       DefaultSelected = $false }
    )
}

function Get-OfficeUpdateChannels {
    [CmdletBinding()]
    param()

    return @(
        [PSCustomObject]@{ Id = 'Current';           Name = 'Current (newest features)' },
        [PSCustomObject]@{ Id = 'MonthlyEnterprise'; Name = 'Monthly Enterprise' },
        [PSCustomObject]@{ Id = 'SemiAnnual';        Name = 'Semi-Annual Enterprise' },
        [PSCustomObject]@{ Id = 'PerpetualVL2024';   Name = 'LTSC 2024 volume' },
        [PSCustomObject]@{ Id = 'PerpetualVL2021';   Name = 'LTSC 2021 volume' },
        [PSCustomObject]@{ Id = 'PerpetualVL2019';   Name = 'Office 2019 volume' },
        [PSCustomObject]@{ Id = 'Broad';             Name = 'Semi-Annual (Broad)' }
    )
}
