import os

from dotenv import load_dotenv
from livekit.agents import Agent, AgentSession, JobContext, WorkerOptions, cli
from livekit.plugins import aliyun, silero

load_dotenv(".env")

AGENT_NAME = os.getenv("AGENT_NAME", "voice-assistant")
LLM_MODEL = os.getenv("ALIYUN_LLM_MODEL", "qwen-plus")
STT_MODEL = os.getenv("ALIYUN_STT_MODEL", "paraformer-realtime-v2")
TTS_MODEL = os.getenv("ALIYUN_TTS_MODEL", "cosyvoice-v2")
TTS_VOICE = os.getenv("ALIYUN_TTS_VOICE", "longxiaochun_v2")
INSTRUCTIONS = os.getenv(
    "AGENT_INSTRUCTIONS",
    "你是一个友好、简洁的中文语音助手。回答要口语化、短句，适合语音播报。",
)


async def entrypoint(ctx: JobContext) -> None:
    await ctx.connect()

    session = AgentSession(
        vad=silero.VAD.load(),
        stt=aliyun.STT(model=STT_MODEL),
        llm=aliyun.LLM(model=LLM_MODEL),
        tts=aliyun.TTS(model=TTS_MODEL, voice=TTS_VOICE),
    )

    agent = Agent(instructions=INSTRUCTIONS)

    await session.start(agent=agent, room=ctx.room)
    await session.generate_reply(instructions="用中文简短问候用户，并询问需要什么帮助。")


if __name__ == "__main__":
    cli.run_app(
        WorkerOptions(
            entrypoint_fnc=entrypoint,
            agent_name=AGENT_NAME,
        )
    )
