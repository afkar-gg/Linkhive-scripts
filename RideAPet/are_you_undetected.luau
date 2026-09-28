while task.wait(1) do
    if game:GetService("Players").LocalPlayer:GetAttribute("BACInvalidated") == true then
        print("DETECTED!!1!11!1!")
    else
        print("ur currently ud")
    end
end