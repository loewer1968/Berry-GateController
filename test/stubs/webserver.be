class MockWebserver
  static var HTTP_GET = 1
  static var HTTP_POST = 2
  var routes
  var args
  var status
  var body
  var allowed
  var headers
  def init()
    self.routes = {}
    self.args = {}
    self.status = nil
    self.body = ""
    self.allowed = true
    self.headers = {}
  end
  def on(route, callback, method) self.routes[route + str(method)] = callback end
  def check_privileged_access() return self.allowed end
  def arg(name) return self.args.contains(name) ? self.args[name] : "" end
  def has_arg(name) return self.args.contains(name) end
  def header(name) return self.headers.contains(name) ? self.headers[name] : nil end
  def arg_size() return size(self.args) end
  def arg_name(index)
    var current = 0
    for key : self.args.keys()
      if current == index return key end
      current += 1
    end
    return nil
  end
  def content_open(status, mime) self.status = status self.body = "" end
  def content_send(content) self.body += content end
  def content_close() end
end
return MockWebserver()
