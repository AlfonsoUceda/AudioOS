# Builds domain records through the same operations the API uses.
module DomainFactory
  def create_user(name = "Dana")
    User.create!(name:, email: "#{name.downcase}-#{SecureRandom.hex(4)}@example.com")
  end

  def create_workspace(owner: create_user) = Workspaces::Create.call(owner:, name: "Studio")

  def create_speaker(workspace, name: "Narrator", voice_id: "mock-alto")
    Speakers::Create.call(workspace:, name:, voices: [ { provider: "mock", voice_id: } ])
  end

  # Sets @user, @workspace, @speaker, @project, @track and @segment.
  def build_project(text: "Hello from the studio")
    @user = create_user
    @workspace = create_workspace(owner: @user)
    @speaker = create_speaker(@workspace)
    @project = Projects::Create.call(workspace: @workspace, author: @user, name: "Radio spot")
    @track = Tracks::Create.call(project: @project, author: @user, name: "Voice")
    @segment = Segments::Create.call(track: @track, author: @user, text:, speaker_id: @speaker.id)
  end

  def create_workflow(steps, name: "Deliver")
    Workflows::Create.call(workspace: @workspace, author: @user, name:, steps:)
  end

  def export_step(**params) = { "operation" => "export", "params" => params.deep_stringify_keys }

  def approval_step(message = "Listen") = { "operation" => "request_approval", "params" => { "message" => message } }

  def start_workflow(steps, project: @project)
    Workflows::Start.call(workflow: create_workflow(steps), project:, requester: @user)
  end

  # Runs background jobs, and the jobs they schedule for later, until none are left.
  def work_through
    50.times do
      return if enqueued_jobs.empty?

      perform_enqueued_jobs(at: Time.current)
      travel 1.minute
    end
    flunk "The jobs never ended."
  end

  def request_generation(segment = @segment, **options)
    Generations::Request.call(segment: segment.reload, requester: @user, **options).generation
  end

  def generate(segment = @segment, **options)
    generation = request_generation(segment, **options)
    Generations::Execute.call(generation.id)
    generation.reload
  end
end
