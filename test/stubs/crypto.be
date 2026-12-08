class MockBytes
  var value
  def init(value) self.value = value end
  def tohex() return str(self.value) end
end
class MockCrypto
  var sequence
  def init() self.sequence = 0 end
  def random(length)
    self.sequence += 1
    return MockBytes(self.sequence)
  end
end
return MockCrypto()
