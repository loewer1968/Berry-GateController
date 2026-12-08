class MockMqtt
  var online
  def init() self.online = true end
  def connected() return self.online end
end
return MockMqtt()
