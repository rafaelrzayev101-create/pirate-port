-- Tiny helper for building UI in code: make("Frame", { props }, { children }).

local Build = {}

function Build.make(className: string, props: { [string]: any }?, children: { Instance }?): any
	local instance = Instance.new(className)
	local parent = nil
	local properties: { [string]: any } = props or {}
	for key, value in properties do
		if key == "Parent" then
			parent = value
		else
			(instance :: any)[key] = value
		end
	end
	local childList: { Instance } = children or {}
	for _, child in childList do
		child.Parent = instance
	end
	if parent ~= nil then
		instance.Parent = parent
	end
	return instance
end

-- Rounded corners, used on almost every panel and button.
function Build.corner(radius: number?): UICorner
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, radius or 10)
	return corner
end

return Build
