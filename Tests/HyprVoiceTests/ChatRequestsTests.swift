import Foundation
import HyprVoice
import Testing

let testModels = Data(
  #"{"models":[{"slug":"first","visibility":"list","display_name":"First"},{"slug":"private","visibility":"hide"},{"slug":"last","visibility":"list","display_name":"Last"}]}"#
    .utf8)
let testEvents = """
  data: {"type":"response.output_text.delta","delta":"Hallo"}

  data: {"type":"response.output_text.delta","delta":" Welt!"}

  data: {"type":"response.completed","response":{"status":"completed"}}

  data: [DONE]

  """

@Test @MainActor func theOfficialCatalogAndTextStreamUseTheSameChatGPTRegistration() async throws {
  var paths: [String] = []
  let service = ChatService { request in
    let url = try #require(request.url)
    paths.append(url.absoluteString)
    #expect(request.value(forHTTPHeaderField: "Authorization") == "Bearer test-access")
    if url.path.hasSuffix("/models") {
      #expect(request.httpBody == nil)
      return ChatResponse(testModels)
    }
    #expect(request.httpMethod == "POST")
    let data = try #require(request.httpBody)
    let object = try #require(JSONSerialization.jsonObject(with: data) as? [String: Any])
    #expect(Set(object.keys) == Set(["model", "store", "stream", "instructions", "input"]))
    #expect(object["model"] as? String == "last")
    #expect(object["store"] as? Bool == false)
    #expect(object["stream"] as? Bool == true)
    #expect(object["input"] as? [[String: String]] == [["role": "user", "content": "hallo welt"]])
    return ChatResponse(Data(testEvents.utf8))
  }
  let models = try await service.models(access: "test-access")
  #expect(models.map(\.slug) == ["first", "last"])
  #expect(models.map(\.name) == ["First", "Last"])
  let corrected = try await service.revise(
    "hallo welt", instructions: "Correct", model: "last", access: "test-access")
  #expect(corrected == "Hallo Welt!")
  #expect(paths == ["https://api.openai.com/v1/models", "https://api.openai.com/v1/responses"])
}

@Test @MainActor func onlyCompleteResponsesReachTheTextFieldAndBillingNeverSwitches() async throws {
  let partial = "data: {\"type\":\"response.output_text.delta\",\"delta\":\"part\"}\n\n"
  for tail in [
    "", "data: [DONE]\n\n",
    "data: {\"type\":\"response.completed\",\"response\":{\"status\":\"incomplete\"}}\n\n",
    "data: {\"type\":\"response.refusal.delta\",\"delta\":\"blocked\"}\n\n" + testEvents,
    "data: {\"type\":\"response.failed\"}\n\n" + testEvents,
  ] {
    let chat = ChatService { _ in ChatResponse(Data((partial + tail).utf8)) }
    await #expect(throws: ChatFailure.unavailable) {
      try await chat.revise("Hello", instructions: "Correct", model: "first", access: "sample")
    }
  }
  for (status, failure) in [
    (401, ChatFailure.signIn), (403, .permission), (429, .limit), (503, .unavailable),
  ] {
    var count = 0
    let chat = ChatService { _ in
      count += 1
      return ChatResponse(Data("{}".utf8), status: status)
    }
    await #expect(throws: failure) {
      try await chat.revise("Hello", instructions: "Correct", model: "first", access: "sample")
    }
    #expect(count == 1)
  }
  let chat = ChatService { _ in
    ChatResponse(
      Data(
        "data: {\"type\":\"error\",\"code\":\"subscription_sharing_usage_limit_exceeded\"}\n\n".utf8
      ))
  }
  await #expect(throws: ChatFailure.limit) {
    try await chat.revise("Hello", instructions: "Correct", model: "first", access: "sample")
  }
}
