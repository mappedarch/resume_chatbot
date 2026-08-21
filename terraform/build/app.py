import json
import os
import logging
import boto3
import time
from botocore.exceptions import ClientError

logger = logging.getLogger()
logger.setLevel(os.environ.get("LOG_LEVEL", "INFO"))

bedrock = boto3.client('bedrock-runtime', region_name=os.environ['AWS_REGION'])
dynamodb = boto3.resource('dynamodb', region_name=os.environ['AWS_REGION'])
table = dynamodb.Table(os.environ['DYNAMODB_TABLE'])

def lambda_handler(event, context):
    # 1. Get the user's question and session ID
    body = json.loads(event.get('body', '{}'))
    question = body.get('question', 'Tell me about your experience')
    session_id = body.get('session_id', 'unknown')

    logger.info(f"Session: {session_id} | Question: {question}")

    # 2. Check/Increment usage in DynamoDB (Max 5)
    try:
        table.update_item(
            Key={
                'PK': f"session#{session_id}",
                'SK': 'usage'
            },
            UpdateExpression="SET #c = if_not_exists(#c, :start) + :inc, #t = :ttl",
            ConditionExpression="attribute_not_exists(PK) OR #c < :limit",
            ExpressionAttributeNames={
                '#c': 'count',
                '#t': 'ttl'
            },
            ExpressionAttributeValues={
                ':start': 0,
                ':inc': 1,
                ':limit': 5,
                ':ttl': int(time.time()) + 86400  # Expire after 24 hours
            },
            ReturnValues="UPDATED_NEW"
        )
    except ClientError as e:
        if e.response['Error']['Code'] == 'ConditionalCheckFailedException':
            # User exceeded 5 questions
            return {
                "statusCode": 429,
                "headers": {
                    "Content-Type": "application/json"
                },
                "body": json.dumps({"answer": "Sie haben das Limit von 5 Fragen erreicht. Ich hoffe, die Antworten waren hilfreich! Bei weiterem Interesse freue ich mich über eine direkte Nachricht über die Kontaktdaten in meinem Lebenslauf."})
            }
        logger.error(f"DynamoDB usage check failed: {e}")
        return {
            "statusCode": 500,
            "headers": {
                "Content-Type": "application/json"
            },
            "body": json.dumps({"answer": "Entschuldigung, da ist etwas schiefgelaufen. Bitte versuchen Sie es erneut oder kontaktieren Sie mich per Telefon/E-Mail/LinkedIn."})
        }

    # 3-6. Retrieve resume context and generate the answer
    try:
        # 3. Get ALL resume chunks from DynamoDB
        response = table.query(
            KeyConditionExpression='PK = :pk',
            ExpressionAttributeValues={':pk': 'resume#nitya'}
        )
        chunks = response.get('Items', [])

        # 4. Combine all chunks into one big context block
        full_context = "\n\n".join([chunk['text'] for chunk in chunks])

        # 5. Read the system prompt from the bundled text file
        with open('system_prompt.txt', 'r') as f:
            system_prompt = f.read().strip()

        # 6. Ask Claude using the full resume
        claude_payload = {
            "anthropic_version": "bedrock-2023-05-31",
            "max_tokens": 500,
            "system": system_prompt,
            "messages": [{
                "role": "user",
                "content": f"Resume Data:\n{full_context}\n\nQuestion: {question}"
            }]
        }

        response = bedrock.invoke_model(
            modelId=os.environ['CLAUDE_MODEL_ID'],
            body=json.dumps(claude_payload)
        )

        answer = json.loads(response['body'].read())['content'][0]['text']

        return {
            "statusCode": 200,
            "headers": {
                "Content-Type": "application/json"
            },
            "body": json.dumps({"answer": answer})
        }

    except Exception as e:
        logger.error(f"Failed to generate answer: {e}")
        return {
            "statusCode": 500,
            "headers": {
                "Content-Type": "application/json"
            },
            "body": json.dumps({"answer": "Entschuldigung, da ist etwas schiefgelaufen. Bitte versuchen Sie es erneut oder kontaktieren Sie mich per Telefon/E-Mail/LinkedIn."})
        }