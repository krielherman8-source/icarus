--!strict

local ClientData = require(script.ClientData)
local HUD = require(script.HUD)
local ShopUI = require(script.ShopUI)
local RunSummary = require(script.RunSummary)
local PoseController = require(script.PoseController)
local FlightVFX = require(script.FlightVFX)
local CatapultController = require(script.CatapultController)
local FlightController = require(script.FlightController)

ClientData.start()
HUD.start()
ShopUI.start()
RunSummary.start()
PoseController.start()
FlightVFX.start()
CatapultController.start()
FlightController.start()
