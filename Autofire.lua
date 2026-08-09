--[[
    Knife Duels Auto Fire Script
    For Delta Executor / Roblox
    Works with Xbox Controller (L2 auto-attack when crosshair on target)
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")
local CoreGui = game:GetService("CoreGui")

local LocalPlayer = Players.LocalPlayer
local Camera = Workspace.CurrentCamera

-- CONFIGURATION
local CONFIG = {
    -- Detection Settings
    MaxDistance = 75,           -- Max range to detect players (studs)
    FOV = 10,                   -- Field of view for detection (lower = more precise)
    RaycastEnabled = true,      -- Check if wall is blocking (true = no wallbang)
    
    -- Attack Settings
    AttackKey = Enum.KeyCode.ButtonL2,  -- L2 on Xbox controller
    AttackCooldown = 0.25,      -- Seconds between attacks (adjust for knife speed)
    
    -- Visual Settings
    ShowFOVCircle = true,       -- Show detection radius
    FOVCircleColor = Color3.fromRGB(0, 255, 0),
    TargetHighlight = true,     -- Highlight locked target
    
    -- GUI Settings
    GUIColor = {
        Background = Color3.fromRGB(35, 35, 35),
        Border = Color3.fromRGB(80, 80, 80),
        Active = Color3.fromRGB(0, 200, 100),
        Inactive = Color3.fromRGB(200, 50, 50),
        Text = Color3.fromRGB(255, 255, 255)
    }
}

-- State
local State = {
    Enabled = false,
    CurrentTarget = nil,
    LastAttack = 0,
    IsAttacking = false
}

-- Create GUI
local ScreenGui = Instance.new("ScreenGui")
ScreenGui.Name = "KnifeDuels_AutoFire"
ScreenGui.ResetOnSpawn = false
ScreenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
ScreenGui.Parent = CoreGui

-- Main Draggable Frame
local MainFrame = Instance.new("Frame")
MainFrame.Name = "AutoFireFrame"
MainFrame.Size = UDim2.new(0, 160, 0, 70)
MainFrame.Position = UDim2.new(0.5, -80, 0.8, 0) -- Bottom center default
MainFrame.BackgroundColor3 = CONFIG.GUIColor.Background
MainFrame.BorderSizePixel = 2
MainFrame.BorderColor3 = CONFIG.GUIColor.Border
MainFrame.Active = true
MainFrame.Draggable = true -- Built-in draggable
MainFrame.Parent = ScreenGui

-- Rounded corners
local Corner = Instance.new("UICorner")
Corner.CornerRadius = UDim.new(0, 10)
Corner.Parent = MainFrame

-- Toggle Button
local ToggleBtn = Instance.new("TextButton")
ToggleBtn.Name = "ToggleButton"
ToggleBtn.Size = UDim2.new(1, -12, 1, -12)
ToggleBtn.Position = UDim2.new(0, 6, 0, 6)
ToggleBtn.BackgroundColor3 = CONFIG.GUIColor.Inactive
ToggleBtn.BorderSizePixel = 0
ToggleBtn.Text = "AUTO FIRE: OFF"
ToggleBtn.TextColor3 = CONFIG.GUIColor.Text
ToggleBtn.TextSize = 14
ToggleBtn.Font = Enum.Font.GothamBold
ToggleBtn.Parent = MainFrame

local BtnCorner = Instance.new("UICorner")
BtnCorner.CornerRadius = UDim.new(0, 6)
BtnCorner.Parent = ToggleBtn

-- Status Label
local StatusLabel = Instance.new("TextLabel")
StatusLabel.Name = "StatusLabel"
StatusLabel.Size = UDim2.new(1, 0, 0, 20)
StatusLabel.Position = UDim2.new(0, 0, 1, 5)
StatusLabel.BackgroundTransparency = 1
StatusLabel.Text = "No Target"
StatusLabel.TextColor3 = Color3.fromRGB(200, 200, 200)
StatusLabel.TextSize = 12
StatusLabel.Font = Enum.Font.Gotham
StatusLabel.Parent = MainFrame

-- FOV Circle (Visual Aid)
local FOVCircle = Instance.new("Frame")
FOVCircle.Name = "FOVCircle"
FOVCircle.Size = UDim2.new(0, CONFIG.FOV * 4, 0, CONFIG.FOV * 4)
FOVCircle.Position = UDim2.new(0.5, -(CONFIG.FOV * 2), 0.5, -(CONFIG.FOV * 2))
FOVCircle.BackgroundTransparency = 1
FOVCircle.BorderSizePixel = 2
FOVCircle.BorderColor3 = CONFIG.FOVCircleColor
FOVCircle.Visible = false
FOVCircle.Parent = ScreenGui

local CircleCorner = Instance.new("UICorner")
CircleCorner.CornerRadius = UDim.new(1, 0)
CircleCorner.Parent = FOVCircle

-- Target Highlight Box
local TargetBox = Instance.new("Frame")
TargetBox.Name = "TargetBox"
TargetBox.Size = UDim2.new(0, 60, 0, 60)
TargetBox.BackgroundTransparency = 1
TargetBox.BorderSizePixel = 2
TargetBox.BorderColor3 = Color3.fromRGB(255, 0, 0)
TargetBox.Visible = false
TargetBox.Parent = ScreenGui

-- FUNCTIONS

-- Update GUI appearance based on state
local function UpdateGUI()
    if State.Enabled then
        ToggleBtn.BackgroundColor3 = CONFIG.GUIColor.Active
        ToggleBtn.Text = "AUTO FIRE: ON"
        FOVCircle.Visible = CONFIG.ShowFOVCircle
    else
        ToggleBtn.BackgroundColor3 = CONFIG.GUIColor.Inactive
        ToggleBtn.Text = "AUTO FIRE: OFF"
        FOVCircle.Visible = false
        TargetBox.Visible = false
        StatusLabel.Text = "No Target"
    end
end

-- Check if player is valid target
local function IsValidTarget(player)
    if not player or player == LocalPlayer then return false end
    if not player.Character then return false end
    if not player.Character:FindFirstChild("Humanoid") then return false end
    if player.Character.Humanoid.Health <= 0 then return false end
    
    -- Team check (if applicable)
    if player.Team == LocalPlayer.Team then return false end
    
    return true
end

-- Get closest player to crosshair
local function GetTargetInCrosshair()
    local closestTarget = nil
    local closestAngle = CONFIG.FOV
    local screenCenter = Vector2.new(Camera.ViewportSize.X / 2, Camera.ViewportSize.Y / 2)
    
    for _, player in ipairs(Players:GetPlayers()) do
        if IsValidTarget(player) then
            local character = player.Character
            local targetPart = character:FindFirstChild("HumanoidRootPart") 
                or character:FindFirstChild("Torso") 
                or character:FindFirstChild("UpperTorso")
            
            if targetPart then
                local screenPos, onScreen = Camera:WorldToViewportPoint(targetPart.Position)
                
                if onScreen then
                    local screenPos2D = Vector2.new(screenPos.X, screenPos.Y)
                    local distanceFromCenter = (screenPos2D - screenCenter).Magnitude
                    
                    -- Check if within FOV
                    if distanceFromCenter < closestAngle then
                        -- Raycast check (wall detection)
                        if CONFIG.RaycastEnabled then
                            local rayParams = RaycastParams.new()
                            rayParams.FilterDescendantsInstances = {LocalPlayer.Character}
                            rayParams.FilterType = Enum.RaycastFilterType.Blacklist
                            
                            local direction = (targetPart.Position - Camera.CFrame.Position).Unit
                            local distance = (targetPart.Position - Camera.CFrame.Position).Magnitude
                            
                            local rayResult = Workspace:Raycast(Camera.CFrame.Position, direction * distance, rayParams)
                            
                            if not rayResult or rayResult.Instance:IsDescendantOf(character) then
                                closestAngle = distanceFromCenter
                                closestTarget = {
                                    Player = player,
                                    Part = targetPart,
                                    ScreenPos = screenPos2D,
                                    Distance = distance
                                }
                            end
                        else
                            closestAngle = distanceFromCenter
                            closestTarget = {
                                Player = player,
                                Part = targetPart,
                                ScreenPos = screenPos2D,
                                Distance = distance
                            }
                        end
                    end
                end
            end
        end
    end
    
    return closestTarget
end

-- Simulate L2 press for attack
local function Attack()
    if tick() - State.LastAttack < CONFIG.AttackCooldown then return end
    
    State.LastAttack = tick()
    State.IsAttacking = true
    
    -- Method 1: Simulate input (most reliable for controllers)
    pcall(function()
        -- Press L2
        local vim = game:GetService("VirtualInputManager")
        vim:SendKeyEvent(true, CONFIG.AttackKey, false, game)
        task.wait(0.05)
        vim:SendKeyEvent(false, CONFIG.AttackKey, false, game)
    end)
    
    -- Method 2: Alternative using input object
    task.delay(0.1, function()
        State.IsAttacking = false
    end)
end

-- Update target box position
local function UpdateTargetBox(target)
    if not target or not State.Enabled then
        TargetBox.Visible = false
        return
    end
    
    local screenPos = target.ScreenPos
    TargetBox.Position = UDim2.new(0, screenPos.X - 30, 0, screenPos.Y - 30)
    TargetBox.Visible = true
end

-- Main loop
ToggleBtn.MouseButton1Click:Connect(function()
    State.Enabled = not State.Enabled
    UpdateGUI()
end)

-- RenderStepped loop for smooth targeting
RunService.RenderStepped:Connect(function()
    if not State.Enabled then return end
    
    local target = GetTargetInCrosshair()
    State.CurrentTarget = target
    
    if target then
        StatusLabel.Text = "Target: " .. target.Player.Name .. " | " .. math.floor(target.Distance) .. "m"
        UpdateTargetBox(target)
        
        -- Auto attack when target in crosshair
        if target.Distance <= CONFIG.MaxDistance then
            Attack()
        end
    else
        StatusLabel.Text = "No Target"
        TargetBox.Visible = false
    end
end)

-- Keyboard toggle (optional)
UserInputService.InputBegan:Connect(function(input, gameProcessed)
    if gameProcessed then return end
    if input.KeyCode == Enum.KeyCode.Insert then -- Press INSERT to toggle
        State.Enabled = not State.Enabled
        UpdateGUI()
    end
end)

-- Initial setup
UpdateGUI()

print("=== Knife Duels Auto Fire Loaded ===")
print("Controls:")
print("- Click the box to toggle Auto Fire")
print("- Press INSERT to toggle")
print("- L2 will auto-trigger when crosshair is on enemy")
