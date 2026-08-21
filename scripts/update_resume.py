import json
import boto3
from decimal import Decimal

# 1. Read the text file
with open('resume.txt', 'r', encoding='utf-8') as f:
    text_data = f.read().strip()

# 2. Connect to AWS
bedrock = boto3.client('bedrock-runtime', region_name='eu-central-1')
dynamodb = boto3.resource('dynamodb', region_name='eu-central-1')
table = dynamodb.Table('nitya-resume-chatbot-vectors')

# 3. Clean up old chunks
print("Cleaning up old data...")
response = table.query(
    KeyConditionExpression='PK = :pk',
    ExpressionAttributeValues={':pk': 'resume#nitya'}
)
for item in response.get('Items', []):
    table.delete_item(Key={'PK': item['PK'], 'SK': item['SK']})

# 4. Create embedding for the entire resume
print("Creating embedding for the full resume...")
response = bedrock.invoke_model(
    modelId="amazon.titan-embed-text-v2:0",
    body=json.dumps({"inputText": text_data})
)

embedding = json.loads(response['body'].read())['embedding']
embedding = [Decimal(str(x)) for x in embedding]

# 5. Save as a single item in DynamoDB
table.put_item(
    Item={
        'PK': 'resume#nitya',
        'SK': 'full_resume',
        'text': text_data,
        'embedding': embedding
    }
)

print("Resume successfully updated as a single chunk!")