$ErrorActionPreference = 'Stop'
$taskBuild = 'C:\Users\zajkowskiwk\Documents\cops-task\artifacts\warsaw27\task_v1_colorbar\build'
$spec = Get-Content -LiteralPath ($taskBuild + '\colorbar_specs.json') -Raw | ConvertFrom-Json
$pptApplication = New-Object -ComObject PowerPoint.Application
$targetDeck = $null
$openedForTask = $false
function ColorValue([string]$hex) {
    $clean = $hex.TrimStart('#')
    $red = [Convert]::ToInt32($clean.Substring(0,2),16)
    $green = [Convert]::ToInt32($clean.Substring(2,2),16)
    $blue = [Convert]::ToInt32($clean.Substring(4,2),16)
    return $red + 256*$green + 65536*$blue
}
try {
    foreach ($openDeck in $pptApplication.Presentations) {
        if ($openDeck.FullName -eq 'C:\Users\zajkowskiwk\Desktop\task_v1.pptx') { $targetDeck = $openDeck; break }
    }
    if ($null -eq $targetDeck) {
        $targetDeck = $pptApplication.Presentations.Open('C:\Users\zajkowskiwk\Desktop\task_v1.pptx',0,0,0)
        $openedForTask = $true
    }
    if ($targetDeck.Slides.Count -ne $spec.slideCount) { throw 'The presentation slide count changed while preparing the colorbar.' }
    $slide = $targetDeck.Slides.Item(3)
    if ($slide.Shapes.Title.TextFrame.TextRange.Text -ne 'A spatial reward landscape') { throw 'Slide 3 changed while preparing the colorbar.' }
    foreach ($existingShape in @($slide.Shapes)) {
        if ($existingShape.Name -eq 'TaskV1_ColorScale') { $existingShape.Delete(); break }
    }
    # Preserve any additional user edits made while the colorbar was prepared.
    $names = @()
    foreach ($item in $spec.shapes) {
        $left = [single]($item.left * .75)
        $top = [single]($item.top * .75)
        $width = [single]($item.width * .75)
        $height = [single]($item.height * .75)
        if ($item.geometry -eq 'textbox') {
            $newShape = $slide.Shapes.AddTextbox(1,$left,$top,$width,$height)
            $newShape.Fill.Visible = 0
            $newShape.TextFrame.MarginLeft = 0
            $newShape.TextFrame.MarginRight = 0
            $newShape.TextFrame.MarginTop = 0
            $newShape.TextFrame.MarginBottom = 0
            $newShape.TextFrame.WordWrap = -1
            $newShape.TextFrame.AutoSize = 0
            $newShape.TextFrame.TextRange.Text = $item.text
            $newShape.TextFrame.TextRange.Font.Name = $item.fontFamily
            $newShape.TextFrame.TextRange.Font.Size = [single]($item.fontSize * .75)
            $newShape.TextFrame.TextRange.Font.Color.RGB = ColorValue $item.color
            $newShape.TextFrame.TextRange.ParagraphFormat.Alignment = 2
        } else {
            $newShape = $slide.Shapes.AddShape(1,$left,$top,$width,$height)
            $newShape.Fill.Solid()
            $newShape.Fill.ForeColor.RGB = ColorValue $item.fill
        }
        $newShape.Line.Visible = 0
        # PowerPoint can resize a new text box as text and fonts are assigned.
        # Restore its authored geometry after applying all text formatting.
        $newShape.Left = $left
        $newShape.Top = $top
        $newShape.Width = $width
        $newShape.Height = $height
        $newShape.Name = $item.name
        $names += $newShape.Name
    }
    $colorScale = $slide.Shapes.Range([object[]]$names).Group()
    $colorScale.Name = 'TaskV1_ColorScale'
    $colorScale.AlternativeText = 'Spatial reward gain color scale. Purple 1 to 1.25; blue 1.25 to 1.5; teal 1.5 to 1.75; green 1.75 to 2; yellow 2 to 2.25 times baseline.'
    $slide.Export($taskBuild + '\updated-slide-3.png','PNG',1600,900)
    $targetDeck.Save()
    $targetDeck.SaveCopyAs('C:\Users\zajkowskiwk\Documents\cops-task\artifacts\warsaw27\task_v1_colorbar\output\task_v1.pptx')
    Write-Output 'Added the matching colorbar to the open task_v1 slide 3 and saved.'
} finally {
    if ($openedForTask -and $null -ne $targetDeck) { $targetDeck.Close() }
    [System.Runtime.InteropServices.Marshal]::ReleaseComObject($pptApplication) | Out-Null
}
