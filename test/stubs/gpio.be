class MockGPIO
  var levels
  def init() self.levels = {32: 1, 14: 1, 15: 1, 4: 1} end
  def digital_read(pin) return self.levels[pin] end
end
return MockGPIO()
