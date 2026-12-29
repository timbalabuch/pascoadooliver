function love.conf(t)
  t.identity = "pascoadooliver"
  t.window.title = "Páscoa do Oliver"
  t.window.width, t.window.height = 640, 480
  t.window.fullscreen = true
  t.window.vsync = 1
  t.modules.physics = false
  t.modules.video = false
  t.modules.touch = false
end
