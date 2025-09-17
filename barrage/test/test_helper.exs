ExUnit.start()

# Define mocks for testing
Mox.defmock(Mock.HttpClient, for: Barrage.HttpClientBehaviour)
