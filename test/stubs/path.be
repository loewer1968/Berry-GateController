class MockPath
  var files
  var fail_rename
  var fail_remove
  def init()
    self.files = {}
    self.fail_rename = nil
    self.fail_remove = nil
  end
  def exists(filename) return self.files.contains(filename) end
  def rename(source, target)
    if source == self.fail_rename return false end
    if !self.exists(source) || self.exists(target) return false end
    self.files[target] = self.files[source]
    self.files.remove(source)
    return true
  end
  def remove(filename)
    if filename == self.fail_remove return false end
    if !self.exists(filename) return false end
    self.files.remove(filename)
    return true
  end
end
return MockPath()
