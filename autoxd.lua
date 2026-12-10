local player = game.Players.LocalPlayer
local character = player.Character or player.CharacterAdded:Wait()
local humanoid = character:WaitForChild("Humanoid")
local rootPart = character:WaitForChild("HumanoidRootPart")
local head = character:WaitForChild("Head")

local function moveToPosition(position, speed)
    local pathfindingService = PathfindingService
    local path = pathfindingService:CreatePath({
        AgentRadius = 2,
        AgentCanJump = true,
        AgentCanSlide = true,
        AgentHeight = 5,
        AgentMaxSlope = 45,
        AgentMaxJumpHeight = 7,
        AgentWalkSpeed = speed,
        AgentClimbSpeed = 10,
        AgentJumpHeight = 7,
        AgentAvoidanceRadius = 2,
        AgentJumpRadius = 2,
        AgentPathRadius = 2
    })

    path:ComputeAsync(rootPart.Position, position)

    if path.Status == Enum.PathStatus.Complete then
        path:MoveTo(rootPart)
    end
end

local function autoGK()
    local field = game.Workspace:WaitForChild("Field")
    local goalArea = field:WaitForChild("GoalArea")
    local goalPosition = goalArea.Position

    while true do
        -- Moverse hacia el área de portería
        moveToPosition(goalPosition, 16)

        -- Esperar un poco antes de intentar parar el balón
        wait(0.5)

        -- Simular la acción de parar el balón
        -- Aquí puedes agregar más lógica para detectar el balón y pararlo
        -- Por ejemplo, puedes usar raycasting para detectar el balón

        -- Esperar un poco antes de volver a la posición inicial
        wait(2)
    end
end

-- Esperar a que el personaje esté listo
player.CharacterAdded:Connect(function(char)
    character = char
    humanoid = char:WaitForChild("Humanoid")
    rootPart = char:WaitForChild("HumanoidRootPart")
    head = char:WaitForChild("Head")

    -- Iniciar el autogol keeper
    autoGK()
end)
